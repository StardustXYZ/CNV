import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'schedule.dart' show validDay;
import 'storage.dart';
import 'storage.dart' as storage_lib show oldWebVotes;

/// V: voglio vederlo, ?: indeciso, S: visto. The same codes as the web version.
const votes = ['V', '?', 'S'];
const voteTitles = {'V': 'Voglio vederlo', '?': 'Indeciso', 'S': 'Visto'};
const _priority = {'S': 3, 'V': 2, '?': 1}; // two merged copies keep the most interested vote
const _sections = ['votes', 'seen', 'exported', 'diary'];

typedef Sections = Map<String, Map<String, Object?>>;

/// When and where a film marked ✓ was seen.
class SeenInfo {
  const SeenInfo(this.date, [this.cinema]);

  final String? date; // "YYYY-MM-DD"; null only in old copies of the web version
  final String? cinema; // cinema slug, null when not given

  Map<String, dynamic> toJson() => {'date': date, 'cinema': cinema};

  static SeenInfo? fromJson(Object? j) {
    if (j is! Map) return null;
    final (date, cinema) = (j['date'], j['cinema']);
    return SeenInfo(date is String ? validDay(date) : null, cinema is String ? cinema : null);
  }
}

/// One entry changed: [value] null means removed.
@immutable
class PersonalChange {
  const PersonalChange(this.section, this.key, this.value);

  final String section; // votes, seen, exported or diary
  final String key; // film code
  final Object? value;

  @override
  bool operator ==(Object other) =>
      other is PersonalChange && other.section == section && other.key == key && jsonEncode(other.value) == jsonEncode(value);

  @override
  int get hashCode => Object.hash(section, key, jsonEncode(value));

  @override
  String toString() => '$section.$key=$value';
}

/// What the account holds, as it arrives (with "pending" when changes made here have not
/// reached the server yet).
class RemoteSnapshot {
  const RemoteSnapshot(this.data, {this.pending = false});

  final Map<String, dynamic>? data; // null: the account has no votes yet
  final bool pending;
}

/// The account copy of the votes (Firestore utenti/{uid}), behind an interface for the tests.
abstract class PersonalRemote {
  String get uid; // whose votes they are
  Future<Map<String, dynamic>?> fetch(); // from the server; null when there is nothing yet
  Stream<RemoteSnapshot> watch();
  Future<void> send(List<PersonalChange> changes);
}

/// The votes of the previous account could not be put aside on this phone.
class _NoRoom implements Exception {
  const _NoRoom();
}

enum SyncState { off, connecting, connected, error }

/// The user's own data: votes, films seen, and what already went to Letterboxd. It is kept
/// on the phone (same shape as the "copia dei voti" of the web version, so that copy can be
/// restored here) and, with an admitted account, also in the account, entry by entry.
///
/// The votes on the phone belong to the last account linked: signing in with another one puts
/// them aside (they come back with their account) instead of giving them to it. Signing out
/// takes them off the phone: the account has them. Deleting the account does too. Votes made without an account go to the
/// first one that signs in.
class PersonalStore extends ChangeNotifier {
  PersonalStore({TextStorage? storage, Future<String?> Function()? oldWebVotes})
      : _storage = storage ?? deviceStorage(),
        _oldWebVotes = oldWebVotes ?? storage_lib.oldWebVotes;

  static const _name = 'personal.json';
  final TextStorage _storage;
  final Future<String?> Function() _oldWebVotes; // the old web version's, in the browser

  Map<int, String> votesById = {};
  Map<int, SeenInfo> seen = {};
  Map<int, String> exported = {}; // film -> day the watchlist CSV was imported on Letterboxd
  Map<int, String> diary = {}; // film -> day the diary CSV was imported on Letterboxd

  // The account link
  PersonalRemote? _remote;
  PersonalRemote? _lastRemote;
  StreamSubscription<RemoteSnapshot>? _watching;
  Sections _sent = {}; // what the account has, as far as we know
  String? _owner; // the account the votes here belong to; null before the first one
  Sections _base = {}; // what the server had last time: the rest was changed on this phone
  int _link = 0; // goes up at every link and unlink: an answer of an older one is ignored
  int _signIns = 0; // goes up at every sign-in: one that starts while leaving stops it
  SyncState sync = SyncState.off;
  bool pending = false; // changes made here not yet on the server
  String? syncError;

  Future<void> _writing = Future.value(); // one write at a time, in order
  bool _disposed = false;

  /// The last change could not be written on the phone: closing the app would lose it.
  bool saveFailed = false;

  String? vote(int film) => votesById[film];

  /// The votes saved here. The first time in the browser, the old web version's votes
  /// (same site) are taken over, so nothing is lost when it is replaced.
  Future<void> load() async {
    try {
      final saved = await _storage.read(_name);
      if (saved != null) {
        final j = jsonDecode(saved);
        _read(j);
        _readLink(j);
      } else if (await _oldWebVotes() case final old?) {
        _read(jsonDecode(old));
        await persist();
      }
    } catch (err) {
      debugPrint('Voti non leggibili: $err');
    }
    notifyListeners();
  }

  Future<void> _save() async {
    notifyListeners();
    _sendChanges();
    await persist();
  }

  /// Writes the data on the phone (the tests replace it).
  @protected
  Future<void> persist() => _writing = _writing.then((_) async {
        var failed = false;
        try {
          await _storage.write(_name, _bundle()); // the data of now, not of when it was asked
        } catch (err) {
          debugPrint('Voti non salvati: $err');
          failed = true;
        }
        if (failed == saveFailed || _disposed) return;
        saveFailed = failed;
        notifyListeners();
      });

  /// The file on the phone: the copy of the votes, plus the account they belong to.
  String _bundle() => jsonEncode({
        ..._asSections(),
        if (_owner != null) ...{'owner': _owner, 'base': _base},
      });

  void _readLink(Object? j) {
    final owner = j is Map ? j['owner'] : null;
    _owner = owner is String ? owner : null;
    _base = _owner == null ? {} : _sectionsOf((j as Map)['base']);
  }

  /// Touching the current vote again removes it. Marking ✓ records [today] (after midnight,
  /// last night) without a cinema yet; any other vote forgets the ✓ and its diary entry.
  Future<void> toggleVote(int film, String vote, {required String today}) async {
    if (votesById[film] == vote) {
      votesById.remove(film);
    } else {
      votesById[film] = vote;
    }
    if (votesById[film] == 'S') {
      seen[film] = SeenInfo(today);
    } else {
      seen.remove(film);
      diary.remove(film);
    }
    await _save();
  }

  /// Day and cinema of a film marked ✓ (nothing for the others).
  Future<void> setSeen(int film, {String? date, String? cinema, bool clearCinema = false}) async {
    if (votesById[film] != 'S') return;
    final old = seen[film];
    seen[film] = SeenInfo(date ?? old?.date, clearCinema ? null : (cinema ?? old?.cinema));
    await _save();
  }

  /// The watchlist file was imported on Letterboxd: these films stay out of the next one.
  Future<void> markExported(Iterable<int> films, String today) async {
    for (final f in films) {
      exported[f] = today;
    }
    await _save();
  }

  /// The diary file was imported on Letterboxd: these films stay out of the next one.
  Future<void> markDiary(Iterable<int> films, String today) async {
    for (final f in films) {
      diary[f] = today;
    }
    await _save();
  }

  /// "Esporta di nuovo": the film goes back in the next watchlist file.
  Future<void> exportAgain(int film) async {
    if (exported.remove(film) != null) await _save();
  }

  /// "Esporta di nuovo": the film goes back in the next diary file.
  Future<void> diaryAgain(int film) async {
    if (diary.remove(film) != null) await _save();
  }

  /// Votes given to a duplicate that the sync merged into another film move to that film.
  Future<void> applyMerges(Map<int, int> merged) async {
    var changed = false;
    // The film that absorbed the duplicate keeps its own date if it has one
    void move<T>(Map<int, T> map, int old, int target) {
      final value = map.remove(old);
      if (value == null) return;
      map.putIfAbsent(target, () => value);
      changed = true;
    }

    for (final e in merged.entries) {
      final (old, target) = (e.key, e.value);
      final v = votesById.remove(old);
      if (v != null) {
        if ((_priority[v] ?? 0) > (_priority[votesById[target]] ?? 0)) votesById[target] = v;
        changed = true;
      }
      move(seen, old, target);
      move(exported, old, target);
      move(diary, old, target);
    }
    if (changed) await _save();
  }

  /// The copy of the votes: the same shape as the web version's ("cnv-voti-….json").
  String exportJson({String? savedAt}) => const JsonEncoder.withIndent(' ').convert({
        ..._asSections(),
        'saved_at': ?savedAt,
      });

  /// Restore a copy (from this app or from the web version), replacing the current data
  /// (in the account too, when linked). Returns how many votes it had; throws
  /// [FormatException] if it is not a copy of the votes.
  Future<int> importJson(String text) async {
    final Object? j;
    try {
      j = jsonDecode(text);
    } on FormatException {
      throw const FormatException('Il file non è una copia dei voti.');
    }
    if (j is! Map || j['votes'] is! Map) throw const FormatException('Il file non è una copia dei voti.');
    _read(j);
    await _save();
    return votesById.length;
  }

  /// How many votes a copy has, before restoring it (for the confirmation).
  static int votesIn(String text) {
    try {
      final j = jsonDecode(text);
      if (j is Map && j['votes'] is Map) {
        return (j['votes'] as Map).entries.where((e) => int.tryParse('${e.key}') != null && votes.contains(e.value)).length;
      }
    } catch (_) {}
    return -1;
  }

  void _read(Object? j) {
    if (j is! Map) return;
    Map<int, T> ids<T>(Object? m, T? Function(Object?) value) => {
          if (m is Map)
            for (final e in m.entries)
              if (int.tryParse('${e.key}') case final id?)
                if (value(e.value) case final v?) id: v,
        };
    // Only V, ? and ✓: the old X ("non mi interessa") of the web version is dropped
    votesById = ids(j['votes'], (v) => v is String && votes.contains(v) ? v : null);
    // A date that is not a day of the calendar would break the pages that show it: left out
    exported = ids(j['exported'], (v) => v is String ? validDay(v) : null);
    seen = ids(j['seen'], SeenInfo.fromJson);
    diary = ids(j['diary'], (v) => v is String ? validDay(v) : null);
  }

  Sections _asSections() => {
        'votes': {for (final e in votesById.entries) '${e.key}': e.value},
        'exported': {for (final e in exported.entries) '${e.key}': e.value},
        'seen': {for (final e in seen.entries) '${e.key}': e.value.toJson()},
        'diary': {for (final e in diary.entries) '${e.key}': e.value},
      };

  /// The data as the store reads it ([j] is a copy or the account document).
  static Sections _sectionsOf(Object? j) {
    final store = PersonalStore().._read(j);
    final sections = store._asSections();
    store.dispose();
    return sections;
  }

  /// What changed from [before] to [after], entry by entry.
  static List<PersonalChange> diff(Sections before, Sections after) => [
        for (final s in _sections) ...[
          for (final e in (after[s] ?? const {}).entries)
            if (jsonEncode(before[s]?[e.key]) != jsonEncode(e.value)) PersonalChange(s, e.key, e.value),
          for (final k in (before[s] ?? const {}).keys)
            if (!(after[s] ?? const {}).containsKey(k)) PersonalChange(s, k, null),
        ],
      ];

  // ------------------------------------------------------------------ account link

  bool get linked => _remote != null;

  /// Links the votes to the account. The first time those already in the account count, and the
  /// ones only on this phone are added to it. Later only what changed on this phone since the
  /// last link is sent, removed votes included: the rest is as the account says. Then every
  /// change goes both ways.
  Future<void> connect(PersonalRemote remote) async {
    ++_signIns;
    final link = ++_link;
    await _unlink();
    if (link != _link) return; // signed out, or another account, meanwhile
    _lastRemote = remote;
    sync = SyncState.connecting;
    syncError = null;
    notifyListeners();
    try {
      if (_owner != null && _owner != remote.uid) {
        await _switchTo(remote.uid, link);
        if (link != _link) return;
      }
      final doc = await remote.fetch();
      if (link != _link) return;
      final account = _sectionsOf(doc);
      final local = _asSections();
      // What was still to be sent when this account signed out from here
      final left = _owner == null ? await _aside(remote.uid) : null;
      if (link != _link) return;
      final Sections merged;
      if (_owner == remote.uid) {
        merged = {for (final s in _sections) s: <String, Object?>{...?account[s]}};
        // No document any more: nothing to compare with, the phone fills it again
        for (final c in diff(doc == null ? const {} : _base, local)) {
          c.value == null ? merged[c.section]!.remove(c.key) : merged[c.section]![c.key] = c.value;
        }
      } else {
        final kept = {for (final s in _sections) s: <String, Object?>{...?account[s]}};
        if (left != null) {
          for (final c in diff(doc == null ? const {} : _sectionsOf(left['base']), _sectionsOf(left))) {
            c.value == null ? kept[c.section]!.remove(c.key) : kept[c.section]![c.key] = c.value;
          }
        }
        merged = {for (final s in _sections) s: <String, Object?>{...?local[s], ...?kept[s]}};
      }
      // A ✓ taken from the phone does not survive if the account says otherwise
      merged['seen']!.removeWhere((k, _) => merged['votes']![k] != 'S');
      merged['diary']!.removeWhere((k, _) => merged['votes']![k] != 'S');
      _read(merged);
      _owner = remote.uid;
      _base = account;
      _sent = account;
      _remote = remote;
      sync = SyncState.connected;
      await _save(); // the votes only on this phone go to the account
      if (link != _link) return;
      if (left != null && !saveFailed) await _clearAside(remote.uid); // now they are among the votes here
      if (link != _link) return;
      // Only now: the first news from the account already includes what was just sent
      _watching = remote.watch().listen(_onRemote, onError: (Object err) {
        debugPrint('Voti dell’account non ricevuti: $err');
        sync = SyncState.error;
        syncError = 'L’account non risponde: esci, rientra e riprova.';
        notifyListeners();
      });
    } catch (err) {
      if (link != _link) return;
      debugPrint('Voti non collegati all’account: $err');
      _remote = null;
      sync = SyncState.error;
      syncError = err is _NoRoom
          ? 'Non riesco a mettere da parte i voti dell’altro account. Libera un po’ di spazio e riprova.'
          : 'Non riesco a raggiungere l’account. Controlla la connessione e riprova.';
      notifyListeners();
    }
  }

  static String _asideName(String uid) => 'voti-$uid.json';

  /// The votes [uid] had left on this phone, if any.
  Future<Map<String, dynamic>?> _aside(String uid) async {
    try {
      final saved = await _storage.read(_asideName(uid));
      final decoded = saved == null ? null : jsonDecode(saved);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (err) {
      debugPrint('Voti messi da parte non leggibili: $err'); // the account has them
    }
    return null;
  }

  /// False when it could not be written: an old copy may still be there.
  Future<bool> _clearAside(String uid) async {
    try {
      await _storage.write(_asideName(uid), 'null');
      return true;
    } catch (err) {
      debugPrint('Voti messi da parte non tolti: $err');
      return false;
    }
  }

  /// The votes on the phone belong to [uid].
  bool belongsTo(String uid) => _owner == uid;

  /// Changes made here that the account has not confirmed yet.
  bool get unsent => _owner != null && diff(_base, _asSections()).isNotEmpty;

  /// Signed out of [uid]: its votes leave the phone, because the account has them. What the
  /// account does not have yet is put aside, and sent when it signs in again from here. False
  /// when there is no room to do it: then the votes stay.
  Future<bool> leave(String uid) async {
    final signIns = _signIns;
    await disconnect();
    if (signIns != _signIns || _owner != uid) return true; // signed in again, or votes without an account
    while (true) {
      final now = _bundle();
      if (!unsent) {
        if (await _aside(uid) != null && !await _clearAside(uid)) return false;
      } else {
        try {
          await _storage.write(_asideName(uid), now);
        } catch (err) {
          debugPrint('Voti non messi da parte: $err');
          return false;
        }
      }
      if (signIns != _signIns) return true;
      if (now == _bundle()) break; // else a vote was given meanwhile
    }
    _read(const {});
    _owner = null;
    _base = {};
    notifyListeners();
    await persist();
    return true;
  }

  /// Another account on this phone: the votes of the previous one are put aside, and the ones
  /// [uid] had left here (if any) come back.
  Future<void> _switchTo(String uid, int link) async {
    final next = await _aside(uid);
    String aside;
    do {
      if (link != _link) return;
      aside = _bundle();
      try {
        await _storage.write(_asideName(_owner!), aside);
      } catch (err) {
        debugPrint('Voti non messi da parte: $err');
        throw const _NoRoom();
      }
    } while (aside != _bundle()); // a vote given meanwhile
    if (link != _link) return;
    _read(next ?? const {});
    _readLink(next);
    if (_owner != uid) {
      _owner = uid;
      _base = {};
    }
    notifyListeners();
    await persist();
  }

  /// Signed in with [uid] but not linked yet (no connection): the votes of another account are
  /// put aside now, so the ones given meanwhile are not taken for its own.
  Future<void> makeRoomFor(String uid) async {
    ++_signIns;
    if (_owner == null || _owner == uid || linked) return;
    try {
      await _switchTo(uid, ++_link);
    } on _NoRoom {
      debugPrint('Voti ancora dell’altro account: riprovo al collegamento');
    }
  }

  /// The account may have lost its document (a deletion stopped halfway): everything on the
  /// phone is sent again, instead of taking the missing votes for removed ones.
  Future<void> resendAll() async {
    final remote = _remote ?? _lastRemote;
    await disconnect();
    if (_owner == null) return;
    _base = {};
    await persist();
    if (remote != null) await connect(remote);
  }

  /// The account [uid] was deleted: its votes leave the phone too, with what it had put aside.
  /// Votes never linked to it stay. False when the phone could not write it: they may come back.
  Future<bool> forgetAccount(String uid) async {
    if (_owner == uid) await disconnect();
    if (_owner == uid) {
      _read(const {});
      _owner = null;
      _base = {};
      notifyListeners();
      await persist();
      if (saveFailed) return false;
    }
    return await _aside(uid) == null || await _clearAside(uid);
  }

  /// Tries the link again after an error.
  Future<void> reconnect() async {
    final remote = _lastRemote;
    if (remote != null) await connect(remote);
  }

  /// No longer linked: the votes stay on this phone (see [leave] for who signs out).
  Future<void> disconnect() {
    ++_link;
    return _unlink();
  }

  Future<void> _unlink() async {
    final watching = _watching;
    _watching = null;
    _remote = null;
    _lastRemote = null;
    _sent = {};
    pending = false;
    if (sync != SyncState.off) {
      sync = SyncState.off;
      syncError = null;
      notifyListeners();
    }
    await watching?.cancel();
  }

  void _onRemote(RemoteSnapshot snap) {
    pending = snap.pending;
    final data = snap.data;
    if (data != null) {
      final account = _sectionsOf(data);
      final changed = diff(_asSections(), account).isNotEmpty;
      if (changed) _read(data); // changed on another phone
      _sent = account;
      // With changes still waiting this is not yet what the server has
      final confirmed = !snap.pending && diff(_base, account).isNotEmpty;
      if (confirmed) _base = account;
      if (changed || confirmed) unawaited(persist());
    }
    if (sync == SyncState.error) {
      sync = SyncState.connected;
      syncError = null;
    }
    notifyListeners();
  }

  void _sendChanges() {
    final remote = _remote;
    if (remote == null) return;
    final now = _asSections();
    final changes = diff(_sent, now);
    if (changes.isEmpty) return;
    _sent = now;
    pending = true;
    // Without connection Firestore keeps them and sends them later: no waiting here
    unawaited(remote.send(changes).catchError((Object err) {
      debugPrint('Voti non mandati all’account: $err');
      sync = SyncState.error;
      syncError = 'Le ultime modifiche non sono arrivate all’account.';
      notifyListeners();
    }));
  }

  @override
  void dispose() {
    _disposed = true;
    ++_link;
    _watching?.cancel();
    super.dispose();
  }
}

/// Gives the pages the user's data (and rebuilds them when it changes).
class PersonalScope extends InheritedNotifier<PersonalStore> {
  const PersonalScope({super.key, required PersonalStore store, required super.child}) : super(notifier: store);

  static PersonalStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PersonalScope>()!.notifier!;

  /// Without being rebuilt when it changes.
  static PersonalStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PersonalScope>()!.notifier!;
}
