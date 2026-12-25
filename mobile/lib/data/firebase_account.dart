import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'account.dart';
import 'cinema_requests.dart';
import 'my_cinemas.dart';
import 'personal.dart';

/// The account on Firebase: login with Google or e-mail and password, open to everyone with a
/// confirmed e-mail, as the Firestore rules decide it (firebase/firestore.rules).
class FirebaseAccountBackend implements AccountBackend {
  FirebaseAccountBackend() {
    _auth.setLanguageCode('it'); // confirmation and password e-mails in Italian
  }

  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;
  bool _googleReady = false;

  static AccountUser? _user(User? u) => u == null
      ? null
      : AccountUser(
          uid: u.uid,
          email: u.email ?? '',
          verified: u.emailVerified,
          name: u.displayName,
          google: u.providerData.any((p) => p.providerId == 'google.com'),
        );

  @override
  Stream<AccountUser?> userChanges() => _auth.userChanges().map(_user);

  @override
  AccountUser? get current => _user(_auth.currentUser);

  @override
  Future<void> signInWithGoogle() async {
    if (kIsWeb) return _signInWithGooglePopup();
    final google = GoogleSignIn.instance;
    try {
      if (!_googleReady) {
        await google.initialize(); // the web client comes from google-services.json
        _googleReady = true;
      }
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) throw const AccountError('Google non ha dato il permesso di accesso. Riprova.');
      await _auth.signInWithCredential(GoogleAuthProvider.credential(idToken: idToken));
    } on GoogleSignInException catch (err) {
      if (err.code == GoogleSignInExceptionCode.canceled) return; // closed by the user
      throw AccountError('Accesso con Google non riuscito (${err.code.name}). Riprova.');
    } on FirebaseAuthException catch (err) {
      throw AccountError(_authMessage(err));
    }
  }

  /// In the browser: Google's own window, opened by Firebase (the phone's way does not exist there).
  Future<void> _signInWithGooglePopup() async {
    try {
      await _auth.signInWithPopup(GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'}));
    } on FirebaseAuthException catch (err) {
      if (err.code == 'popup-closed-by-user' || err.code == 'cancelled-popup-request') return; // closed by the user
      throw AccountError(_authMessage(err));
    }
  }

  @override
  Future<void> signInWithEmail(String email, String password) =>
      _guard(() => _auth.signInWithEmailAndPassword(email: email, password: password));

  @override
  Future<void> register(String email, String password) => _guard(() async {
        final cred = await _auth.createUserWithEmailAndPassword(email: email, password: password);
        await cred.user?.sendEmailVerification();
      });

  @override
  Future<void> sendPasswordReset(String email) => _guard(() => _auth.sendPasswordResetEmail(email: email));

  @override
  Future<void> sendVerification() => _guard(() async => _auth.currentUser?.sendEmailVerification());

  @override
  Future<AccountUser?> reload() async {
    final u = _auth.currentUser;
    if (u == null) return null;
    await _guard(() async {
      await u.reload();
      await _auth.currentUser?.getIdToken(true); // the rules see the confirmed e-mail only in a new token
    });
    return _user(_auth.currentUser);
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    if (_googleReady) await GoogleSignIn.instance.signOut();
  }

  @override
  Future<bool> isAdmitted(String uid) async {
    try {
      await _db.doc('utenti/$uid').get(const GetOptions(source: Source.server));
      return true;
    } on FirebaseException catch (err) {
      if (err.code == 'permission-denied') return false;
      rethrow;
    }
  }

  @override
  PersonalRemote personalRemote(String uid) => FirebasePersonalRemote(_db.doc('utenti/$uid'));

  @override
  CinemaRemote cinemaRemote(String uid) => FirebaseCinemaRemote(_db.doc('utenti/$uid'));

  @override
  RequestRemote requestRemote(String uid) => FirebaseRequestRemote(_db.collection('utenti/$uid/richieste'));

  @override
  Future<String?> notifyMode(String uid) async {
    final snap = await _db.doc('utenti/$uid').get();
    final mode = snap.data()?['notify'];
    return mode is String ? mode : null;
  }

  @override
  Future<void> setNotifyMode(String uid, String mode) =>
      _db.doc('utenti/$uid').set({'notify': mode}, SetOptions(merge: true));

  @override
  Future<bool> lastDays(String uid) async => (await _db.doc('utenti/$uid').get()).data()?['lastDays'] == true;

  @override
  Future<void> setLastDays(String uid, bool on) => _db.doc('utenti/$uid').set({'lastDays': on}, SetOptions(merge: true));

  @override
  Future<void> savePhone(String uid, String phone, String token) =>
      _db.doc('utenti/$uid/telefoni/$phone').set(
        {'token': token, 'updated': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );

  @override
  Future<void> saveLocalReleases(String uid, String phone, Map<String, String> dates, String today) async {
    final ref = _db.doc('utenti/$uid/telefoni/$phone');
    try {
      final releases = (await ref.get()).data()?['localReleases'];
      final saved = releases is Map ? releases.cast<String, dynamic>() : <String, dynamic>{};
      final next = phoneReleases(saved, dates, today);
      if (!mapEquals(saved, next)) await ref.update({'localReleases': next});
    } on FirebaseException catch (err) {
      if (err.code == 'permission-denied' || err.code == 'not-found') {
        throw const AccountError('Il telefono non ha potuto registrare le uscite locali.');
      }
      rethrow;
    }
  }

  @override
  Future<void> removePhone(String uid, String phone) => _db.doc('utenti/$uid/telefoni/$phone').delete();

  @override
  Future<void> reauthenticate(String uid, {String? password}) async {
    AccountChanged.check(_auth.currentUser?.uid, uid);
    final user = _auth.currentUser!;
    try {
      if (password != null) {
        await user.reauthenticateWithCredential(EmailAuthProvider.credential(email: user.email ?? '', password: password));
      } else if (kIsWeb) {
        await user.reauthenticateWithPopup(GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'}));
      } else {
        final google = GoogleSignIn.instance;
        if (!_googleReady) {
          await google.initialize();
          _googleReady = true;
        }
        final idToken = (await google.authenticate()).authentication.idToken;
        if (idToken == null) throw const AccountError('Google non ha dato il permesso di accesso. Riprova.');
        await user.reauthenticateWithCredential(GoogleAuthProvider.credential(idToken: idToken));
      }
    } on GoogleSignInException catch (err) {
      if (err.code == GoogleSignInExceptionCode.canceled) throw const AccountError('Conferma annullata: l’account non è stato eliminato.');
      throw AccountError('Accesso con Google non riuscito (${err.code.name}). Riprova.');
    } on FirebaseAuthException catch (err) {
      if (err.code == 'popup-closed-by-user' || err.code == 'cancelled-popup-request') {
        throw const AccountError('Conferma annullata: l’account non è stato eliminato.');
      }
      throw AccountError(_authMessage(err));
    }
  }

  @override
  Future<void> deleteAccount(String uid) async {
    AccountChanged.check(_auth.currentUser?.uid, uid);
    final user = _auth.currentUser!;
    final reauth = ReauthNeeded(google: user.providerData.any((p) => p.providerId == 'google.com'));
    await _guard(() async {
      final token = await user.getIdTokenResult(true);
      if (needsFreshSignIn(signedIn: token.authTime, issued: token.issuedAtTime)) throw reauth;
    });
    AccountChanged.check(_auth.currentUser?.uid, uid);
    try {
      // The data first, while the rules still let this account in. What cannot be deleted here
      // (an e-mail never confirmed has no data anyway) is removed by the nightly cleanup on GitHub
      final phones = await _db.collection('utenti/${user.uid}/telefoni').get();
      for (final phone in phones.docs) {
        await phone.reference.delete();
      }
      await _db.doc('utenti/${user.uid}').delete();
    } on FirebaseException catch (err) {
      if (err.code != 'permission-denied') {
        throw AccountError('Dati non cancellati (${err.code}). Controlla la connessione e riprova.');
      }
    }
    try {
      final asked = await _db.collection('utenti/${user.uid}/richieste').get();
      for (final request in asked.docs) {
        await request.reference.delete();
      }
    } on FirebaseException catch (err) {
      debugPrint('Richieste non cancellate: ${err.code}'); // the votes are gone: go on, the cleanup takes these
    }
    AccountChanged.check(_auth.currentUser?.uid, uid); // the data took a while
    try {
      await user.delete();
    } on FirebaseAuthException catch (err) {
      if (err.code == 'requires-recent-login') {
        throw reauth;
      }
      throw AccountError(_authMessage(err));
    }
    if (_googleReady) await GoogleSignIn.instance.signOut();
  }

  static Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on FirebaseAuthException catch (err) {
      throw AccountError(_authMessage(err));
    }
  }

  static String _authMessage(FirebaseAuthException err) => switch (err.code) {
        'invalid-email' => 'L’indirizzo email non è valido.',
        'user-disabled' => 'Questo account è stato disattivato.',
        'user-not-found' || 'wrong-password' || 'invalid-credential' => 'Email o password sbagliate.',
        'email-already-in-use' => 'Esiste già un account con questa email: accedi, o recupera la password.',
        'weak-password' => 'La password è troppo debole: usane una di almeno 6 caratteri.',
        'too-many-requests' => 'Troppi tentativi: aspetta qualche minuto e riprova.',
        'network-request-failed' => 'Senza connessione: riprova quando sei online.',
        'account-exists-with-different-credential' =>
          'Questa email ha già un account con un altro modo di accesso: usa quello.',
        'popup-blocked' => 'Il browser ha bloccato la finestra di Google: permetti le finestre di questo sito e riprova.',
        'unauthorized-domain' => 'Questo indirizzo non è autorizzato per l’accesso: va aggiunto nella console di Firebase.',
        _ => 'Accesso non riuscito (${err.code}).',
      };
}

/// The votes in Firestore, utenti/{uid}: one document with the same maps as the copy of the
/// votes. Each change touches only its entry, so two phones changing different films do not
/// overwrite each other. Firestore keeps the changes made without connection and sends them
/// when it comes back.
class FirebasePersonalRemote implements PersonalRemote {
  FirebasePersonalRemote(this._doc);

  final DocumentReference<Map<String, dynamic>> _doc;

  @override
  String get uid => _doc.id;

  @override
  Future<Map<String, dynamic>?> fetch() async {
    final snap = await _doc.get(const GetOptions(source: Source.server));
    return snap.exists ? snap.data() : null;
  }

  @override
  Stream<RemoteSnapshot> watch() => _doc
      .snapshots(includeMetadataChanges: true) // also when the server confirms what was sent
      .map((s) => RemoteSnapshot(s.exists ? s.data() : null, pending: s.metadata.hasPendingWrites));

  @override
  Future<void> send(List<PersonalChange> changes) {
    final data = <String, dynamic>{'updated': FieldValue.serverTimestamp()};
    for (final c in changes) {
      (data[c.section] ??= <String, dynamic>{})[c.key] = c.value ?? FieldValue.delete();
    }
    return _doc.set(data, SetOptions(merge: true));
  }
}

/// The cinemas chosen, in the same document as the votes. The whole list is written each
/// time: the last choice made counts.
class FirebaseCinemaRemote implements CinemaRemote {
  FirebaseCinemaRemote(this._doc);

  final DocumentReference<Map<String, dynamic>> _doc;

  @override
  String get uid => _doc.id;

  @override
  Future<Set<String>?> fetch() async => hiddenCinemasOf((await _doc.get(const GetOptions(source: Source.server))).data());

  @override
  Stream<Set<String>?> watch() => _doc.snapshots().map((s) => hiddenCinemasOf(s.data()));

  @override
  Future<void> send(Set<String> hidden) =>
      _doc.set({'hiddenCinemas': [...hidden]..sort()}, SetOptions(merge: true));
}

/// The cinemas asked for, one document each. Written with transactions, that need the
/// connection: a plain write would wait on the phone and leave on its own later.
class FirebaseRequestRemote implements RequestRemote {
  FirebaseRequestRemote(this._requests);

  final CollectionReference<Map<String, dynamic>> _requests;

  static const _wait = Duration(seconds: 15);

  @override
  Future<List<CinemaRequest>> fetch() async {
    final found = await _requests.get(const GetOptions(source: Source.server)).timeout(_wait);
    return [
      for (final doc in found.docs)
        if (doc.data() case {'name': final String name, 'town': final String town})
          CinemaRequest(id: doc.id, name: name, town: town, url: switch (doc.data()['url']) { final String url => url, _ => null }),
    ]..sort((a, b) => (int.tryParse(a.id) ?? 0) - (int.tryParse(b.id) ?? 0));
  }

  @override
  Future<void> send(CinemaRequest request) => _requests.firestore.runTransaction((t) async {
        final ref = _requests.doc(request.id);
        // Sent meanwhile from another phone: the rules would refuse it anyway
        if ((await t.get(ref)).exists) throw const AccountError('Riprova: l’elenco delle richieste era cambiato.');
        t.set(ref, {
          'name': request.name,
          'town': request.town,
          'url': ?request.url,
          'created': FieldValue.serverTimestamp(),
        });
      }, timeout: _wait);

  @override
  Future<void> withdraw(CinemaRequest request) => _requests.firestore.runTransaction((t) async {
        final ref = _requests.doc(request.id);
        final saved = (await t.get(ref)).data();
        if (saved == null) return; // already taken back
        if (saved['name'] != request.name || saved['town'] != request.town || saved['url'] != request.url) {
          throw const AccountError('Riprova: l’elenco delle richieste era cambiato.');
        }
        t.delete(ref);
      }, timeout: _wait);
}
