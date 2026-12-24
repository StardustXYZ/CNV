import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'account.dart';
import 'personal.dart';
import 'release_notifications.dart';
import 'repository.dart';
import 'storage.dart';

/// Which notifications the account wants: every film new in theaters, only its V ones, none.
const notifyModes = ['all', 'v', 'off'];
// {V}: the bookmark of "Voglio vederlo", drawn by TextWithBookmark
const notifyLabels = {'all': 'Tutti i film nuovi', 'v': 'Solo i miei {V}', 'off': 'Nessuna'};

/// Firebase Cloud Messaging behind an interface, so the tests can do without it.
abstract class PushBackend {
  Future<bool> requestPermission(); // asks Android (13+) the first time
  Future<bool> hasPermission();
  Future<String?> token();
  Future<void> deleteToken(); // what was sent to the old token no longer arrives here
  Stream<String> tokenRefresh();
  Stream<String> foreground(); // the text of a notification arrived with the app open
}

/// The notifications of the signed-in account: the choices are kept in the account
/// (utenti/{uid}.notify for the films new in theaters, .lastDays for the last days of its V
/// films) and this phone is registered there (utenti/{uid}/telefoni) while at least one is
/// on, so the nightly job of GitHub knows where to send them. Off until the user turns them on.
class NotificationStore extends ChangeNotifier {
  NotificationStore(this.account, this._backend, this._push, {Future<String> Function()? phoneId, ReleaseAlarms? alarms, TextStorage? storage})
      : _phoneId = phoneId ?? _savedPhoneId,
        _alarms = alarms,
        _storage = storage ?? deviceStorage() {
    account.addListener(_update);
    account.beforeSignOut.add(_forgetPhone);
    _refresh = _push.tokenRefresh().listen(_onToken);
    unawaited(_dropToken());
    _update();
  }

  final AccountStore account;
  final AccountBackend _backend;
  final PushBackend _push;
  final Future<String> Function() _phoneId;
  final ReleaseAlarms? _alarms;
  final TextStorage _storage;
  static const _dropName = 'codice-da-annullare.txt';
  bool? _mustDrop; // the phone may still be registered in an account that signed out
  Future<void>? _dropping;
  bool _registered = true; // in this account, as far as we know (until read, it may be)
  Listenable? _releaseChanges;
  VoidCallback? _onReleaseChange;
  Future<void> _releaseWork = Future.value();
  Map<String, String>? _savedDates;
  StreamSubscription<String>? _refresh;
  String? _uid;

  String mode = 'off';
  bool lastDays = false; // "Ultimi giorni dei miei V"
  bool loading = false;
  bool busy = false;
  String? problem;

  bool get ready => _uid != null && !loading;

  /// Some notice is on: this phone has to stay registered.
  bool get anyOn => mode != 'off' || lastDays;

  void _update() {
    final user = account.user;
    final uid = user != null && account.admission == Admission.admitted ? user.uid : null;
    if (uid == _uid) return;
    _uid = uid;
    _registered = true;
    _savedDates = null;
    unawaited(_dropToken());
    mode = 'off';
    lastDays = false;
    loading = false;
    problem = null;
    if (uid != null) unawaited(_load(uid));
    notifyListeners();
  }

  /// La copia sul telefono, i dati nuovi, i voti e la scelta delle notifiche
  /// possono arrivare in qualsiasi ordine. Si legge sempre l'ultimo stato.
  /// Contano solo i cinema seguiti, come nel server (for_account in app/services/news.py): così un
  /// film annunciato qui a mezzanotte non arriva di nuovo con il giro notturno.
  void watchReleases(DataStore store, PersonalStore personal) {
    final alarms = _alarms;
    if (alarms == null) return;
    stopWatchingReleases();
    void update() {
      unawaited(_dropToken()); // the connection may be back
      _releaseWork = _releaseWork.then((_) async {
        if (_releaseChanges == null || loading || busy) return;
        if (account.admission == Admission.checking || account.admission == Admission.error) return;
        final uid = _uid;
        if (uid == null && account.user == null && _backend.current != null) return;
        final data = store.mine;
        if (mode != 'off' && data == null) return;
        final today = romeDay(store.now);
        final dates = await syncReleases(alarms, data, today, uid == null ? 'off' : mode, personal.votesById);
        if (uid == null || uid != _uid || !anyOn || mapEquals(dates, _savedDates)) return;
        try {
          await _backend.saveLocalReleases(uid, await _phoneId(), dates, today);
        } on AccountError {
          // Con le vecchie regole Firestore resta attivo il solo invio del server.
          await syncReleases(alarms, null, today, 'off', const {});
          rethrow;
        }
        if (_uid == uid) _savedDates = dates;
      }).catchError((Object err) { debugPrint('Avvisi di uscita non aggiornati: $err'); });
    }

    _onReleaseChange = update;
    _releaseChanges = Listenable.merge([this, store, personal])..addListener(update);
    update();
  }

  void stopWatchingReleases() {
    if (_onReleaseChange != null) _releaseChanges?.removeListener(_onReleaseChange!);
    _releaseChanges = null;
    _onReleaseChange = null;
  }

  Future<void> _load(String uid) async {
    loading = true;
    notifyListeners();
    try {
      final saved = await _backend.notifyMode(uid);
      final savedLastDays = await _backend.lastDays(uid);
      if (_uid != uid) return;
      mode = notifyModes.contains(saved) ? saved! : 'off';
      lastDays = savedLastDays;
      if (anyOn) {
        final permitted = await _push.hasPermission();
        if (_uid != uid) return;
        if (permitted) {
          await _register(uid); // back on this phone (or a new token): registered again, without asking
        } else {
          // A new phone, or the app installed again: Android has to give the permission first
          mode = 'off';
          lastDays = false;
          problem = 'Su questo telefono le notifiche non sono ancora attive: scegli di nuovo quali vuoi.';
        }
      } else {
        _registered = false;
      }
    } catch (err) {
      debugPrint('Notifiche non lette: $err');
    } finally {
      // Another account signed in meanwhile waits for its own choice
      if (_uid == uid) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> _register(String uid) async {
    await _dropToken();
    if (_mustDrop ?? false) throw const AccountError('Non riesco ad attivare le notifiche. Controlla la connessione e riprova.');
    final token = await _push.token();
    if (token == null || token.isEmpty) throw const AccountError('Il telefono non ha dato il codice per le notifiche.');
    _registered = true;
    await _backend.savePhone(uid, await _phoneId(), token);
    _savedDates = null; // Il telefono potrebbe essere stato rimosso e registrato di nuovo.
  }

  /// The user's choice: turning them on asks Android for the permission.
  Future<void> setMode(String value) async {
    final uid = _uid;
    if (uid == null || !notifyModes.contains(value) || value == mode) return;
    busy = true;
    problem = null;
    notifyListeners();
    try {
      if (value == 'off') {
        await _backend.setNotifyMode(uid, 'off');
        if (!lastDays) await _backend.removePhone(uid, await _phoneId()); // nothing else to send here
      } else {
        if (!await _push.requestPermission()) {
          problem = 'Android non ha dato il permesso: attiva le notifiche di CNV dalle impostazioni del telefono, poi riprova.';
          return;
        }
        await _register(uid);
        await _backend.setNotifyMode(uid, value);
      }
      mode = value;
    } on AccountError catch (err) {
      problem = err.message;
    } catch (err) {
      debugPrint('Notifiche non cambiate: $err');
      problem = 'Non riesco a salvare la scelta. Controlla la connessione e riprova.';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// "Ultimi giorni dei miei V": turning it on asks Android for the permission, as the other choice.
  Future<void> setLastDays(bool on) async {
    final uid = _uid;
    if (uid == null || on == lastDays) return;
    busy = true;
    problem = null;
    notifyListeners();
    try {
      if (on) {
        if (!await _push.requestPermission()) {
          problem = 'Android non ha dato il permesso: attiva le notifiche di CNV dalle impostazioni del telefono, poi riprova.';
          return;
        }
        await _register(uid);
        await _backend.setLastDays(uid, true);
      } else {
        await _backend.setLastDays(uid, false);
        if (mode == 'off') await _backend.removePhone(uid, await _phoneId());
      }
      lastDays = on;
    } on AccountError catch (err) {
      problem = err.message;
    } catch (err) {
      debugPrint('Ultimi giorni non cambiati: $err');
      problem = 'Non riesco a salvare la scelta. Controlla la connessione e riprova.';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  void _onToken(String token) {
    final uid = _uid;
    if (uid == null || !anyOn) return;
    unawaited(_phoneId()
        .then((id) => _backend.savePhone(uid, id, token))
        .catchError((Object err) => debugPrint('Nuovo codice notifiche non salvato: $err')));
  }

  /// Before signing out: this phone stops getting the account's notifications (the choice
  /// stays in the account, for when it signs in again).
  Future<void> _forgetPhone() async {
    final alarms = _alarms;
    if (alarms != null) {
      try {
        await _releaseWork;
        await syncReleases(alarms, null, romeDay(DateTime.now()), 'off', const {});
      } catch (err) {
        debugPrint('Avvisi di uscita non cancellati: $err');
      }
    }
    // Without connection at the start the account is not checked: the phone may be registered
    final user = account.user;
    if (user == null || !user.verified || !_registered) return;
    try {
      // Offline Firestore would wait for the connection, and the account would never sign out
      await _backend.removePhone(user.uid, await _phoneId()).timeout(const Duration(seconds: 5));
    } catch (err) {
      debugPrint('Telefono non tolto: $err');
      _mustDrop = true;
      try {
        await _storage.write(_dropName, 'si');
      } catch (err) {
        debugPrint('Codice da annullare non segnato: $err');
      }
      await _dropToken();
    }
  }

  /// The phone could not be taken off an account that signed out: its token is cancelled, so
  /// the notifications of that account no longer arrive here. Tried until it works; GitHub
  /// then removes the phone that does not answer.
  Future<void> _dropToken() => _dropping ??= _tryDrop().whenComplete(() => _dropping = null);

  Future<void> _tryDrop() async {
    try {
      _mustDrop ??= (await _storage.read(_dropName))?.trim() == 'si';
      if (!_mustDrop!) return;
      await _push.deleteToken().timeout(const Duration(seconds: 5));
      _mustDrop = false;
      await _storage.write(_dropName, 'no');
    } catch (err) {
      debugPrint('Codice notifiche non annullato: $err');
    }
  }

  /// A random name for this installation of the app, kept on the phone.
  static Future<String> _savedPhoneId() async {
    final storage = deviceStorage();
    final saved = (await storage.read('telefono.txt'))?.trim();
    if (saved != null && RegExp(r'^[A-Za-z0-9_-]{8,64}$').hasMatch(saved)) return saved;
    const chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random.secure();
    final id = List.generate(22, (_) => chars[random.nextInt(chars.length)]).join();
    await storage.write('telefono.txt', id);
    return id;
  }

  @override
  void dispose() {
    stopWatchingReleases();
    account.removeListener(_update);
    account.beforeSignOut.remove(_forgetPhone);
    _refresh?.cancel();
    super.dispose();
  }
}
