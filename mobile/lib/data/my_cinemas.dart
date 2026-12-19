import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'storage.dart';

/// The cinemas off in the account document (utenti/{uid}.hiddenCinemas); null: never chosen.
Set<String>? hiddenCinemasOf(Map<String, dynamic>? doc) => switch (doc?['hiddenCinemas']) {
      final List slugs => {...slugs.whereType<String>()},
      _ => null,
    };

/// The choice kept in the account, behind an interface for the tests.
abstract class CinemaRemote {
  String get uid;
  Future<Set<String>?> fetch(); // from the server; null when never chosen
  Stream<Set<String>?> watch(); // also what was sent from here, before the server answers
  Future<void> send(Set<String> hidden); // ends when the server has it
}

/// "I miei cinema": the cinemas the user does not follow. The ones off are kept, not the ones
/// followed: without a choice all are followed, and a cinema added to CNV shows up by itself.
///
/// Like the votes, the choice on the phone belongs to the last account linked: the account's
/// own counts more, unless it was changed here and not sent yet; another account starts from
/// its own, or from all the cinemas.
class MyCinemas extends ChangeNotifier {
  MyCinemas({TextStorage? storage}) : _storage = storage ?? deviceStorage();

  static const _name = 'cinema.json';
  final TextStorage _storage;

  Set<String> get hidden => _hidden;
  Set<String> _hidden = const {};

  /// The account refused the choice: for now it holds only here.
  bool notInAccount = false;

  String? _owner; // the account the choice belongs to; null before the first one
  bool _changed = false; // chosen here, and the account may not have it yet
  int _choices = 0; // goes up at every choice: an answer about an older one is ignored
  CinemaRemote? _remote;
  bool _linked = false;
  int _link = 0; // goes up at every link and unlink, for the same reason
  StreamSubscription<Set<String>?>? _watching;
  Set<String>? _latest; // the last one heard from the account after sending ours
  Future<void>? _loading;

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final text = await _storage.read(_name);
      final saved = text == null ? null : jsonDecode(text);
      if (saved is! Map || _choices > 0) return;
      if (saved['owner'] case final String uid) _owner = uid;
      _changed = saved['changed'] == true;
      if (saved['hidden'] case final List slugs) _use({...slugs.whereType<String>()});
    } catch (err) {
      debugPrint('Cinema scelti non letti: $err');
    }
  }

  /// False when the choice could not be saved here: it holds until the app is closed.
  Future<bool> choose(Set<String> hidden) async {
    _choices++;
    _changed = _changed || !setEquals(hidden, _hidden);
    _use(hidden);
    final saved = await _persist();
    if (_linked && _changed) {
      _send();
    } else {
      unawaited(retry());
    }
    return saved;
  }

  Future<bool> _persist() async {
    try {
      await _storage.write(
        _name,
        jsonEncode({'hidden': [..._hidden]..sort(), 'owner': _owner, 'changed': _changed}),
      );
      return true;
    } catch (err) {
      debugPrint('Cinema scelti non salvati: $err');
      return false;
    }
  }

  void _use(Set<String> hidden) {
    if (setEquals(hidden, _hidden)) return;
    _hidden = Set.unmodifiable(hidden);
    notifyListeners();
  }

  // ------------------------------------------------------------------ account link

  Future<void> connect(CinemaRemote remote) async {
    final link = ++_link;
    await _unlink();
    if (link != _link) return; // signed out, or another account, meanwhile
    _remote = remote;
    await makeRoomFor(remote.uid);
    if (link != _link) return;
    if (_owner == null) {
      // The first account: a choice made before signing in counts less than its own, one
      // made from now on counts more
      _owner = remote.uid;
      _changed = false;
    }
    try {
      final saved = await remote.fetch();
      if (link != _link) return;
      // Never chosen in the account (or its document is gone): it takes the one of the phone
      _changed = _changed || (saved == null && _hidden.isNotEmpty);
      if (!_changed && saved != null) _use(saved);
      _linked = true;
      await _persist();
      if (link != _link) return;
      if (_changed) _send();
      _watching = remote.watch().listen(_onRemote, onError: (Object err) {
        debugPrint('Cinema scelti non ricevuti dall’account: $err');
        _linked = false;
      });
    } catch (err) {
      debugPrint('Cinema scelti non collegati all’account: $err');
    }
  }

  /// Signed in with [uid]: the choice of another account is not its own. That one finds it
  /// again in its account.
  Future<void> makeRoomFor(String uid) async {
    if (_owner == null || _owner == uid) return;
    _owner = uid;
    _changed = false;
    _use(const {});
    await _persist();
  }

  /// Tries again, when the link or the last sending did not work.
  Future<void> retry() async {
    final remote = _remote;
    if (remote != null && (!_linked || notInAccount)) await connect(remote);
  }

  /// The account may have lost its document (a deletion stopped halfway).
  Future<void> resend() async {
    final remote = _remote;
    if (remote != null) await connect(remote);
  }

  /// Signed out: the choice stays on this phone, no longer linked.
  Future<void> disconnect() {
    ++_link;
    _remote = null;
    return _unlink();
  }

  /// The account was deleted: the choice stays here, and goes to the next account.
  Future<void> forgetAccount() async {
    await disconnect();
    if (_owner == null) return;
    _owner = null;
    _changed = false;
    await _persist();
  }

  Future<void> _unlink() async {
    final watching = _watching;
    _watching = null;
    _linked = false;
    _latest = null;
    _setRefused(false);
    await watching?.cancel();
  }

  void _setRefused(bool refused) {
    if (refused == notInAccount) return;
    notInAccount = refused;
    notifyListeners();
  }

  void _onRemote(Set<String>? saved) {
    _latest = saved;
    // Until the account has the choice made here, what it says is older
    if (_changed || saved == null || setEquals(saved, _hidden)) return;
    _use(saved);
    unawaited(_persist());
  }

  void _send() {
    final remote = _remote;
    if (remote == null) return;
    final link = _link, choice = _choices;
    _latest = null;
    // Without connection this ends when it comes back, or never if the app is closed first:
    // then "changed" is still on the phone, and the next link sends it again
    unawaited(remote.send(_hidden).then((_) {
      if (link != _link || choice != _choices) return;
      _changed = false;
      _setRefused(false);
      if (_latest case final now?) _use(now); // changed on another phone just after
      unawaited(_persist());
    }).catchError((Object err) {
      debugPrint('Cinema scelti non mandati all’account: $err');
      if (link == _link) _setRefused(true);
    }));
  }
}
