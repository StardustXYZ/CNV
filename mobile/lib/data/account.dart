import 'dart:async';

import 'package:flutter/foundation.dart';

import 'cinema_requests.dart';
import 'my_cinemas.dart';
import 'personal.dart';

/// The signed-in account, as the app needs it.
@immutable
class AccountUser {
  const AccountUser({required this.uid, required this.email, required this.verified, this.name, this.google = false});

  final String uid;
  final String email;
  final bool verified; // e-mail confirmed (Google accounts always are)
  final String? name;
  final bool google;
}

/// What the account can do in CNV, as the Firestore rules say.
enum Admission { none, checking, admitted, notAdmitted, error }

/// Dopo mezzanotte Android può avere già mostrato l'avviso di oggi.
/// Fino a fine giornata GitHub deve sapere che è stato programmato.
Map<String, String> phoneReleases(Map<String, dynamic> saved, Map<String, String> dates, String today) => {
      for (final entry in saved.entries)
        if (entry.value == today) entry.key: today,
      ...dates,
    };

/// A problem with words for the user.
class AccountError implements Exception {
  const AccountError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The account is no longer the one the user was asked about: on the web it is the same in all
/// the tabs, so another tab can change it while a window is open. The action stops here.
class AccountChanged extends AccountError {
  const AccountChanged(super.message);

  /// Throws unless [current] is still [expected]. To be called right before what cannot be undone.
  static void check(String? current, String expected) {
    if (current == expected) return;
    throw AccountChanged(current == null
        ? 'Mi sono fermato: nel frattempo sei uscito dall’account. Per eliminarlo rientra e riprova.'
        : 'Mi sono fermato: nel frattempo è entrato un altro account. Per eliminare quello di prima rientra e riprova.');
  }
}

/// Firebase wants a recent sign-in before deleting the account: the app asks for it again
/// (Google's window, or the password) and then retries.
class ReauthNeeded extends AccountError {
  const ReauthNeeded({required this.google}) : super('Per sicurezza conferma di nuovo chi sei.');

  final bool google; // signed in with Google (else e-mail and password)
}

/// Firebase deletes an account only within 5 minutes from the sign-in. It is checked before
/// touching the data, on the server's times ([issued] is when it gave the token): otherwise
/// the data would be gone and the account still there.
bool needsFreshSignIn({required DateTime? signedIn, required DateTime? issued}) =>
    signedIn == null || issued == null || issued.difference(signedIn) > const Duration(minutes: 4);

/// Firebase behind an interface, so the tests can do without it.
abstract class AccountBackend {
  Stream<AccountUser?> userChanges();
  AccountUser? get current;
  Future<void> signInWithGoogle();
  Future<void> signInWithEmail(String email, String password);
  Future<void> register(String email, String password); // also sends the confirmation e-mail
  Future<void> sendPasswordReset(String email);
  Future<void> sendVerification();
  Future<AccountUser?> reload(); // the e-mail may have been confirmed meanwhile
  Future<void> signOut();

  /// Whether the rules let this account in (reading its own document): every account with a
  /// confirmed e-mail.
  Future<bool> isAdmitted(String uid);

  /// A fresh sign-in, asked by Firebase before deleting the account ([password] for e-mail accounts).
  /// Throws [AccountChanged] if the account is no longer [uid].
  Future<void> reauthenticate(String uid, {String? password});

  /// The account copy of the votes of [uid].
  PersonalRemote personalRemote(String uid);

  /// The cinemas [uid] does not follow (utenti/{uid}.hiddenCinemas).
  CinemaRemote cinemaRemote(String uid);

  /// The cinemas [uid] asked for (utenti/{uid}/richieste).
  RequestRemote requestRemote(String uid);

  /// Notifications: the account's choice (utenti/{uid}.notify) and its phones.
  Future<String?> notifyMode(String uid);
  Future<void> setNotifyMode(String uid, String mode);

  /// The "ultimi giorni" notice for the account's V films (utenti/{uid}.lastDays).
  Future<bool> lastDays(String uid);
  Future<void> setLastDays(String uid, bool on);
  Future<void> savePhone(String uid, String phone, String token);
  Future<void> saveLocalReleases(String uid, String phone, Map<String, String> dates, String today);
  Future<void> removePhone(String uid, String phone);

  /// Deletes the account's data in Firestore (votes, phones, cinemas asked for) and the account itself.
  /// Throws [ReauthNeeded], with nothing deleted yet, when Firebase wants a recent sign-in first,
  /// and [AccountChanged] if the account is no longer [uid].
  Future<void> deleteAccount(String uid);
}

/// The account part of the app: who is signed in and whether Firebase lets it in.
/// Without a backend (Firebase not started, or in the tests) the account is not available
/// and CNV works as before.
class AccountStore extends ChangeNotifier {
  AccountStore(this._backend) {
    _sub = _backend?.userChanges().listen(_onUser);
  }

  final AccountBackend? _backend;
  StreamSubscription<AccountUser?>? _sub;

  bool get available => _backend != null;
  AccountUser? user;
  Admission admission = Admission.none;
  bool busy = false;

  /// Run before signing out, while still signed in (e.g. to unregister this phone).
  final beforeSignOut = <Future<void> Function()>[];

  /// Run once signed out by the user, with the account that left.
  final afterSignOut = <Future<void> Function(String uid)>[];

  /// Run once the account has been deleted, with the account that is gone.
  final afterDelete = <Future<void> Function(String uid)>[];

  /// Run when the deletion failed: the data may be gone with the account still there.
  final afterFailedDelete = <Future<void> Function()>[];

  /// Where the votes of [uid] are kept in the account (null without Firebase).
  PersonalRemote? remoteFor(String uid) => _backend?.personalRemote(uid);

  /// Where the cinemas chosen by [uid] are kept in the account.
  CinemaRemote? cinemasFor(String uid) => _backend?.cinemaRemote(uid);

  /// Where the cinemas asked for by [uid] are kept in the account.
  RequestRemote? requestsFor(String uid) => _backend?.requestRemote(uid);

  void _onUser(AccountUser? u) {
    final changed = u?.uid != user?.uid || u?.verified != user?.verified;
    user = u;
    if (u == null) {
      admission = Admission.none;
      notifyListeners();
    } else if (changed) {
      checkAdmission();
    } else {
      notifyListeners();
    }
  }

  /// Ask the rules whether this account is in (it is, once the e-mail is confirmed).
  Future<void> checkAdmission() async {
    final u = user, backend = _backend;
    if (u == null || backend == null) return;
    if (!u.verified) {
      admission = Admission.none; // first the e-mail must be confirmed
      notifyListeners();
      return;
    }
    admission = Admission.checking;
    notifyListeners();
    Admission answer;
    try {
      answer = await backend.isAdmitted(u.uid) ? Admission.admitted : Admission.notAdmitted;
    } catch (err) {
      debugPrint('Ammissione non controllata: $err');
      answer = Admission.error;
    }
    if (user?.uid != u.uid) return; // signed out, or another account, meanwhile
    admission = answer;
    notifyListeners();
  }

  /// Runs an account action, showing it as busy; errors come back with words for the user.
  Future<void> _run(Future<void> Function(AccountBackend backend) action) async {
    final backend = _backend;
    if (backend == null) throw const AccountError("L'accesso non è disponibile in questa versione.");
    busy = true;
    notifyListeners();
    try {
      await action(backend);
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> signInWithGoogle() => _run((b) => b.signInWithGoogle());
  Future<void> signInWithEmail(String email, String password) => _run((b) => b.signInWithEmail(email.trim(), password));
  Future<void> register(String email, String password) => _run((b) => b.register(email.trim(), password));
  Future<void> sendPasswordReset(String email) => _run((b) => b.sendPasswordReset(email.trim()));
  Future<void> sendVerification() => _run((b) => b.sendVerification());
  Future<void> signOut() => _run((b) async {
        final uid = user?.uid;
        for (final hook in [...beforeSignOut]) {
          await hook();
        }
        await b.signOut();
        if (uid == null) return;
        for (final hook in [...afterSignOut]) {
          await hook(uid);
        }
      });

  /// "Elimina l'account": its data in Firebase, the account and its votes on the phone.
  /// [uid] is the account the user confirmed: another one is never deleted in its place.
  Future<void> deleteAccount(String uid) => _run((b) async {
        try {
          await b.deleteAccount(uid);
        } on ReauthNeeded {
          rethrow; // asked before touching the data
        } on AccountChanged {
          rethrow; // the votes on the phone are not to be sent to the account that came in
        } catch (_) {
          for (final hook in [...afterFailedDelete]) {
            await hook();
          }
          rethrow;
        }
        for (final hook in [...afterDelete]) {
          await hook(uid);
        }
      });

  /// Signs in again before deleting the account, when Firebase asks for it.
  Future<void> reauthenticate(String uid, {String? password}) =>
      _run((b) => b.reauthenticate(uid, password: password));

  /// "Ho confermato": reads the account again; if the e-mail is now confirmed, checks it.
  Future<bool> reloadVerified() async {
    var verified = false;
    await _run((b) async {
      final u = await b.reload();
      if (u != null) _onUser(u);
      verified = u?.verified ?? false;
    });
    return verified;
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

/// A plausible e-mail address (Firebase checks it for real).
bool looksLikeEmail(String text) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text.trim());
