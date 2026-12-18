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
const notifyLabels = {'all': 'Tutti i film nuovi', 'v': 'Solo i miei V', 'off': 'Nessuna'};

/// Firebase Cloud Messaging behind an interface, so the tests can do without it.
abstract class PushBackend {
  Future<bool> requestPermission(); // asks Android (13+) the first time
  Future<bool> hasPermission();
  Future<String?> token();
  Stream<String> tokenRefresh();
  Stream<String> foreground(); // the text of a notification arrived with the app open
}

/// The notifications of the signed-in account: the choices are kept in the account
/// (utenti/{uid}.notify for the films new in theaters, .lastDays for the last days of its V
/// films) and this phone is registered there (utenti/{uid}/telefoni) while at least one is
/// on, so the nightly job of GitHub knows where to send them. Off until the user turns them on.
class NotificationStore extends ChangeNotifier {
  NotificationStore(this.account, this._backend, this._push, {Future<String> Function()? phoneId, ReleaseAlarms? alarms})
      : _phoneId = phoneId ?? _savedPhoneId,
        _alarms = alarms {
    account.addListener(_update);
    account.beforeSignOut.add(_forgetPhone);
    _refresh = _push.tokenRefresh().listen(_onToken);
    _update();
  }

  final AccountStore account;
  final AccountBackend _backend;
  final PushBackend _push;
  final Future<String> Function() _phoneId;
  final ReleaseAlarms? _alarms;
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
    _savedDates = null;
    mode = 'off';
    lastDays = false;
    problem = null;
    if (uid != null) unawaited(_load(uid));
    notifyListeners();
  }

  /// La copia sul telefono, i dati nuovi, i voti e la scelta delle notifiche
  /// possono arrivare in qualsiasi ordine. Si legge sempre l'ultimo stato.
  void watchReleases(DataStore store, PersonalStore personal) {
    final alarms = _alarms;
    if (alarms == null) return;
    stopWatchingReleases();
    void update() {
      _releaseWork = _releaseWork.then((_) async {
        if (_releaseChanges == null || loading || busy) return;
        if (account.admission == Admission.checking || account.admission == Admission.error) return;
        final uid = _uid;
        if (uid == null && account.user == null && _backend.current != null) return;
        final data = store.data;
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
        if (await _push.hasPermission()) {
          await _register(uid); // back on this phone (or a new token): registered again, without asking
        } else {
          // A new phone, or the app installed again: Android has to give the permission first
          mode = 'off';
          lastDays = false;
          problem = 'Su questo telefono le notifiche non sono ancora attive: scegli di nuovo quali vuoi.';
        }
      }
    } catch (err) {
      debugPrint('Notifiche non lette: $err');
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> _register(String uid) async {
    final token = await _push.token();
    if (token == null || token.isEmpty) throw const AccountError('Il telefono non ha dato il codice per le notifiche.');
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
    final uid = _uid;
    final alarms = _alarms;
    if (alarms != null) {
      try {
        await _releaseWork;
        await syncReleases(alarms, null, romeDay(DateTime.now()), 'off', const {});
      } catch (err) {
        debugPrint('Avvisi di uscita non cancellati: $err');
      }
    }
    if (uid == null || !anyOn) return;
    try {
      await _backend.removePhone(uid, await _phoneId());
    } catch (err) {
      debugPrint('Telefono non tolto: $err');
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
