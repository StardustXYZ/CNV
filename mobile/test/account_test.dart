import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/account.dart';
import 'package:cnv/data/sync.dart';
import 'package:cnv/data/cinema_requests.dart';
import 'package:cnv/data/my_cinemas.dart';
import 'package:cnv/data/personal.dart';
import 'package:cnv/data/repository.dart';
import 'package:cnv/data/storage.dart';
import 'package:cnv/main.dart';
import 'package:cnv/pages/account_page.dart';
import 'package:cnv/widgets/letterboxd_widgets.dart' show shareTextFile;
import 'package:cnv/widgets/page_parts.dart';

import 'cinema_sync_test.dart' show FakeCinemaCloud, FakeCinemaRemote;
import 'personal_test.dart' show MemoryPersonal;
import 'programme_test.dart' show sample;
import 'sync_test.dart' show FakeCloud, FakeRemote;
import 'widget_test.dart' show openSettings, storeWith;

/// The requests of an account, as the rules keep them: ids from 1 to 10, never overwritten.
class FakeRequests implements RequestRemote {
  final docs = <String, CinemaRequest>{};
  bool offline = false;
  bool answerLost = false; // written, but the answer does not come back
  Completer<void>? slow;

  @override
  Future<List<CinemaRequest>> fetch() async => offline ? throw Exception('unavailable') : [...docs.values];

  @override
  Future<void> send(CinemaRequest request) async {
    await slow?.future;
    if (offline || docs.containsKey(request.id)) throw Exception('unavailable');
    docs[request.id] = request;
    if (answerLost) throw Exception('deadline-exceeded');
  }

  @override
  Future<void> withdraw(CinemaRequest request) async {
    if (offline) throw Exception('unavailable');
    if (docs[request.id] != request) throw const AccountError('Riprova: l’elenco delle richieste era cambiato.');
    docs.remove(request.id);
  }
}

/// Firebase as the rules would answer: every account with a confirmed e-mail is in.
class FakeBackend implements AccountBackend {
  final _users = StreamController<AccountUser?>.broadcast();
  AccountUser? _current;
  final accounts = <String, String>{'amico@example.com': 'segreta1'}; // e-mail -> password
  final verifiedEmails = <String>{'amico@example.com'};
  final sent = <String>[];
  bool offline = false;
  Completer<void>? slow; // the answer about the account arrives only when this ends
  bool needsRecentLogin = false; // Firebase asks for a fresh sign-in before deleting
  final reauths = <String>[];
  bool failsHalfway = false; // the data is deleted, the account is not

  void _set(AccountUser? u) {
    _current = u;
    _users.add(u);
  }

  AccountUser _emailUser(String email) =>
      AccountUser(uid: email.split('@').first, email: email, verified: verifiedEmails.contains(email));

  @override
  Stream<AccountUser?> userChanges() => _users.stream;

  @override
  AccountUser? get current => _current;

  @override
  Future<void> signInWithGoogle() async =>
      _set(const AccountUser(uid: 'capo', email: 'capo@gmail.com', verified: true, name: 'Capo', google: true));

  @override
  Future<void> signInWithEmail(String email, String password) async {
    if (accounts[email] != password) throw const AccountError('Email o password sbagliate.');
    _set(_emailUser(email));
  }

  @override
  Future<void> register(String email, String password) async {
    if (accounts.containsKey(email)) throw const AccountError('Esiste già un account con questa email.');
    accounts[email] = password;
    sent.add('conferma:$email');
    _set(_emailUser(email));
  }

  @override
  Future<void> sendPasswordReset(String email) async => sent.add('password:$email');

  @override
  Future<void> sendVerification() async => sent.add('conferma:${_current!.email}');

  @override
  Future<AccountUser?> reload() async {
    final u = _current == null ? null : _emailUser(_current!.email);
    if (u != null) _current = u;
    return u;
  }

  @override
  Future<void> signOut() async => _set(null);

  @override
  Future<bool> isAdmitted(String uid) async {
    if (offline) throw Exception('unavailable');
    final admitted = _current?.verified ?? false;
    await slow?.future;
    return admitted;
  }

  @override
  Future<void> reauthenticate(String uid, {String? password}) async {
    AccountChanged.check(_current?.uid, uid);
    final u = _current!;
    if (password != null && accounts[u.email] != password) throw const AccountError('Email o password sbagliate.');
    reauths.add(password == null ? 'google' : 'password');
    needsRecentLogin = false;
  }

  final cloud = FakeCloud();

  @override
  PersonalRemote personalRemote(String uid) => FakeRemote(cloud, uid);

  final cinemas = FakeCinemaCloud();

  @override
  CinemaRemote cinemaRemote(String uid) => FakeCinemaRemote(cinemas, uid);

  final requests = <String, FakeRequests>{}; // uid -> the cinemas asked for

  @override
  RequestRemote requestRemote(String uid) => requests[uid] ??= FakeRequests();

  final notify = <String, String>{}; // uid -> choice
  final phones = <String, Map<String, String>>{}; // uid -> phone -> token
  final localReleases = <String, Map<String, String>>{};

  @override
  Future<String?> notifyMode(String uid) async => notify[uid];

  @override
  Future<void> setNotifyMode(String uid, String mode) async => notify[uid] = mode;

  final lastDaysOn = <String, bool>{}; // uid -> "ultimi giorni"

  @override
  Future<bool> lastDays(String uid) async => lastDaysOn[uid] ?? false;

  @override
  Future<void> setLastDays(String uid, bool on) async => lastDaysOn[uid] = on;

  @override
  Future<void> savePhone(String uid, String phone, String token) async => (phones[uid] ??= {})[phone] = token;

  @override
  Future<void> saveLocalReleases(String uid, String phone, Map<String, String> dates, String today) async {
    localReleases[phone] = phoneReleases(localReleases[phone] ?? {}, dates, today);
  }

  @override
  Future<void> removePhone(String uid, String phone) async {
    if (offline) throw Exception('unavailable');
    phones[uid]?.remove(phone);
    localReleases.remove(phone);
  }

  final deleted = <String>[];

  @override
  Future<void> deleteAccount(String expected) async {
    AccountChanged.check(_current?.uid, expected);
    if (needsRecentLogin) throw ReauthNeeded(google: _current!.google);
    final uid = _current!.uid;
    if (failsHalfway) {
      cloud.docs.remove(uid);
      throw const AccountError('Senza connessione: riprova quando sei online.');
    }
    phones.remove(uid);
    notify.remove(uid);
    lastDaysOn.remove(uid);
    cinemas.hidden.remove(uid);
    requests.remove(uid);
    cloud.docs.remove(uid);
    deleted.add(uid);
    _set(null);
  }
}

Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  // On the web the account is the same in all the tabs: it may change under an open window
  for (final when in ['the question', 'the password']) {
    testWidgets('another account came in during $when: nothing is deleted', (tester) async {
      final backend = FakeBackend()
        ..accounts['altro@example.com'] = 'segreta3'
        ..verifiedEmails.add('altro@example.com')
        ..needsRecentLogin = when == 'the password';
      final account = AccountStore(backend);
      addTearDown(account.dispose);
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(CnvApp(
        personal: MemoryPersonal(),
        account: account,
        store: await storeWith(LoadResult(sample(), offline: false)),
      ));
      await account.signInWithEmail('amico@example.com', 'segreta1');
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Profilo')));
      await tester.pumpAndSettle();
      await openSettings(tester);
      await tester.ensureVisible(find.text('Elimina l’account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elimina l’account'));
      await tester.pumpAndSettle();
      if (when == 'the password') {
        await tester.tap(find.text('Elimina'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const ValueKey('password')), 'segreta3');
      }
      await backend.signInWithEmail('altro@example.com', 'segreta3'); // from another tab
      await tester.pump();
      await tester.tap(find.text(when == 'the password' ? 'Conferma' : 'Elimina'));
      await tester.pumpAndSettle();
      expect(backend.deleted, isEmpty);
      expect(backend.reauths, isEmpty);
      expect(find.textContaining('è entrato un altro account'), findsOneWidget);
      expect(find.text('Account eliminato.'), findsNothing);
    });
  }

  test('the answer about an account that signed out meanwhile is not taken for the next one', () async {
    final backend = FakeBackend();
    final account = AccountStore(backend);
    final slow = backend.slow = Completer<void>();
    await account.signInWithGoogle();
    await Future<void>.delayed(Duration.zero);
    expect(account.admission, Admission.checking);
    await account.signOut();
    await account.register('nuovo@example.com', 'segreta2'); // its e-mail is not confirmed yet
    await Future<void>.delayed(Duration.zero);
    slow.complete();
    await Future<void>.delayed(Duration.zero);
    expect(account.user!.uid, 'nuovo');
    expect(account.admission, Admission.none);
  });

  group('the account store', () {
    test('Google: admitted at once', () async {
      final store = AccountStore(FakeBackend());
      await store.signInWithGoogle();
      await settle();
      expect(store.user!.email, 'capo@gmail.com');
      expect(store.admission, Admission.admitted);
      await store.signOut();
      await settle();
      expect(store.user, isNull);
      expect(store.admission, Admission.none);
    });

    test('a new e-mail account waits for the confirmation, then is checked', () async {
      final backend = FakeBackend();
      final store = AccountStore(backend);
      await store.register(' nuovo@example.com ', 'password');
      await settle();
      expect(backend.sent, ['conferma:nuovo@example.com']);
      expect(store.user!.verified, isFalse);
      expect(store.admission, Admission.none); // not checked before the confirmation
      expect(await store.reloadVerified(), isFalse);

      backend.verifiedEmails.add('nuovo@example.com');
      expect(await store.reloadVerified(), isTrue);
      await settle();
      expect(store.admission, Admission.admitted);
    });

    test('anyone with a confirmed e-mail is in; without connection, an error', () async {
      final backend = FakeBackend()
        ..accounts['estraneo@example.com'] = 'password'
        ..verifiedEmails.add('estraneo@example.com');
      final store = AccountStore(backend);
      await store.signInWithEmail('estraneo@example.com', 'password');
      await settle();
      expect(store.admission, Admission.admitted);
      backend.offline = true;
      await store.checkAdmission();
      expect(store.admission, Admission.error);
    });

    test('wrong password: the error has words for the user', () async {
      final store = AccountStore(FakeBackend());
      await expectLater(store.signInWithEmail('amico@example.com', 'no'), throwsA(isA<AccountError>()));
      expect(store.busy, isFalse);
    });

    test('without Firebase the account is not available', () async {
      final store = AccountStore(null);
      expect(store.available, isFalse);
      await expectLater(store.signInWithGoogle(), throwsA(isA<AccountError>()));
    });

    test('deleting wants a sign-in of the last minutes, checked before touching the data', () {
      final issued = DateTime.utc(2026, 12, 19, 10);
      bool needs(int minutes) => needsFreshSignIn(signedIn: issued.subtract(Duration(minutes: minutes)), issued: issued);
      expect(needs(1), isFalse);
      expect(needs(5), isTrue);
      expect(needsFreshSignIn(signedIn: null, issued: issued), isTrue);
    });

    test('e-mail addresses', () {
      expect(looksLikeEmail('a@b.it'), isTrue);
      expect(looksLikeEmail(' a.b@c.example.com '), isTrue);
      expect(looksLikeEmail('a@b'), isFalse);
      expect(looksLikeEmail('a b@c.it'), isFalse);
    });
  });

  group('the Account box of the Profilo page', () {
    Future<FakeBackend> openProfilo(WidgetTester tester, {AccountStore? account, PersonalStore? personal}) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);
      final backend = FakeBackend();
      await tester.pumpWidget(CnvApp(
        store: await storeWith(LoadResult(sample(), offline: false)),
        personal: personal ?? MemoryPersonal(),
        account: account ?? AccountStore(backend),
      ));
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Profilo')));
      await tester.pumpAndSettle();
      return backend;
    }

    testWidgets('without Firebase it says so', (tester) async {
      await openProfilo(tester, account: AccountStore(null));
      expect(find.textContaining("L'accesso non è disponibile"), findsOneWidget);
    });

    testWidgets('Google: admitted, signs out', (tester) async {
      await openProfilo(tester);
      await tester.tap(find.text('Accedi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accedi con Google'));
      await tester.pumpAndSettle();
      expect(find.text('CAPO'), findsOneWidget);
      expect(find.text('capo@gmail.com'), findsOneWidget);
      expect(find.byType(StatusNote), findsNothing); // all is well: nothing to say
      await openSettings(tester);
      await tester.ensureVisible(find.text('TMDB, siti dei cinema, licenze'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('TMDB, siti dei cinema, licenze'));
      await tester.pumpAndSettle();
      expect(find.text('Codice utente: capo'), findsOneWidget);
      expect(find.textContaining('is not endorsed, certified, or otherwise approved by TMDB'), findsOneWidget);
      expect(find.bySemanticsLabel('The Movie Database (TMDB)'), findsOneWidget);
      expect(find.textContaining('CNV è un’app indipendente'), findsOneWidget);
      await tester.tapAt(const Offset(200, 5)); // closes the sheet
      await tester.pumpAndSettle();
      expect(find.text('Codice utente: capo'), findsNothing);
      expect(find.textContaining('ammessi'), findsNothing);

      await openSettings(tester);
      await tester.ensureVisible(find.text('Esci'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Esci'));
      await tester.pumpAndSettle();
      expect(find.textContaining('spariscono su questo telefono'), findsOneWidget);
      await tester.tap(find.text('Esci').last); // the button of the window
      await tester.pumpAndSettle();
      expect(find.text('SENZA ACCOUNT'), findsOneWidget);
      expect(find.text('Accedi'), findsOneWidget);
    });

    testWidgets('with the votes in the account: the question says they leave the phone, and they do', (tester) async {
      final account = AccountStore(FakeBackend()), personal = PersonalStore(storage: MemoryStorage())..votesById = {1: 'V'};
      VoteSync(account, personal);
      await openProfilo(tester, account: account, personal: personal);
      await account.signInWithGoogle();
      await tester.pumpAndSettle();
      expect(personal.belongsTo('capo'), isTrue);
      await openSettings(tester);
      await tester.ensureVisible(find.text('Esci'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Esci'));
      await tester.pumpAndSettle();
      expect(find.textContaining('spariscono su questo telefono'), findsOneWidget);
      expect(find.textContaining('Le ultime modifiche'), findsNothing);
      await tester.tap(find.text('Esci').last);
      await tester.pumpAndSettle();
      expect(find.text('SENZA ACCOUNT'), findsOneWidget);
      expect(personal.votesById, isEmpty);
    });

    testWidgets('a new e-mail account: the form checks it, then the confirmation', (tester) async {
      final backend = await openProfilo(tester);
      await tester.tap(find.text('Accedi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accedi con email e password'));
      await tester.pumpAndSettle();
      expect(find.byType(EmailLoginPage), findsOneWidget);
      await tester.tap(find.text('Sono nuovo'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('email')), 'nuovo@example');
      await tester.enterText(find.byKey(const ValueKey('password')), '123');
      await tester.tap(find.text('Crea l’account'));
      await tester.pumpAndSettle();
      expect(find.text('Scrivi un indirizzo email valido.'), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('email')), 'nuovo@example.com');
      await tester.tap(find.text('Crea l’account'));
      await tester.pumpAndSettle();
      expect(find.text('La password deve avere almeno 6 caratteri.'), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('password')), 'password');
      await tester.tap(find.text('Crea l’account'));
      await tester.pumpAndSettle();
      expect(find.byType(EmailLoginPage), findsNothing); // back to Profilo
      expect(find.textContaining('Ti ho mandato un’email di conferma a nuovo@example.com'), findsOneWidget);

      await tester.tap(find.text('Ho confermato'));
      await tester.pumpAndSettle();
      expect(find.text('L’email non risulta ancora confermata.'), findsOneWidget);

      backend.verifiedEmails.add('nuovo@example.com'); // confirmed: in at once, no list
      await tester.tap(find.text('Ho confermato'));
      await tester.pumpAndSettle();
      expect(find.byType(StatusNote), findsNothing); // all is well: nothing to say
    });

    testWidgets('deleting the account with its votes: a copy first, then they leave the phone', (tester) async {
      final backend = FakeBackend(), account = AccountStore(backend);
      final personal = PersonalStore(storage: MemoryStorage())..votesById = {1: 'V'};
      VoteSync(account, personal);
      final shared = <(String, String)>[], real = shareTextFile;
      shareTextFile = (context, name, content, mime) async => shared.add((name, content));
      addTearDown(() => shareTextFile = real);
      await openProfilo(tester, account: account, personal: personal);
      await account.signInWithGoogle();
      await tester.pumpAndSettle();
      await openSettings(tester);
      await tester.ensureVisible(find.text('Elimina l’account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elimina l’account'));
      await tester.pumpAndSettle();
      expect(find.textContaining('spariscono anche su questo telefono'), findsOneWidget);
      await tester.tap(find.text('Salva una copia'));
      await tester.pumpAndSettle();
      expect(PersonalStore.votesIn(shared.single.$2), 1);
      expect(backend.deleted, isEmpty); // the question is still open
      await tester.tap(find.text('Elimina'));
      await tester.pumpAndSettle();
      expect(backend.deleted, ['capo']);
      expect(personal.votesById, isEmpty);
      expect(find.text('Account eliminato.'), findsOneWidget);
    });

    testWidgets('deleting the account: confirmed, data gone', (tester) async {
      final backend = await openProfilo(tester);
      await tester.tap(find.text('Accedi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accedi con Google'));
      await tester.pumpAndSettle();
      backend.cloud.docs['capo'] = {'votes': {'1': 'V'}};
      await openSettings(tester);
      await tester.ensureVisible(find.text('Elimina l’account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elimina l’account'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Non si può annullare'), findsOneWidget);
      await tester.tap(find.text('Annulla'));
      await tester.pumpAndSettle();
      expect(backend.deleted, isEmpty);

      // Closing the window without a button (a touch outside it) is "Annulla" too
      await tester.tap(find.text('Elimina l’account'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.textContaining('Non si può annullare'), findsNothing);
      expect(backend.deleted, isEmpty);

      await openSettings(tester);
      await tester.ensureVisible(find.text('Elimina l’account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elimina l’account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elimina'));
      await tester.pumpAndSettle();
      expect(backend.deleted, ['capo']);
      expect(backend.cloud.docs['capo'], isNull);
      expect(find.text('Account eliminato.'), findsOneWidget);
      expect(find.text('Accedi'), findsOneWidget);
    });

    testWidgets('deleting asks to sign in again when Firebase wants it: Google', (tester) async {
      final backend = await openProfilo(tester);
      await tester.tap(find.text('Accedi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accedi con Google'));
      await tester.pumpAndSettle();
      backend.needsRecentLogin = true;
      await openSettings(tester);
      await tester.ensureVisible(find.text('Elimina l’account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elimina l’account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elimina'));
      await tester.pumpAndSettle();
      expect(backend.reauths, ['google']);
      expect(backend.deleted, ['capo']);
      expect(find.text('Account eliminato.'), findsOneWidget);
    });

    testWidgets('deleting an e-mail account asks for the password again; closing it deletes nothing', (tester) async {
      final backend = await openProfilo(tester);
      await tester.tap(find.text('Accedi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accedi con email e password'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('email')), 'amico@example.com');
      await tester.enterText(find.byKey(const ValueKey('password')), 'segreta1');
      await tester.tap(find.text('Accedi'));
      await tester.pumpAndSettle();
      backend.needsRecentLogin = true;

      await openSettings(tester);
      await tester.ensureVisible(find.text('Elimina l’account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elimina l’account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elimina'));
      await tester.pumpAndSettle();
      expect(find.textContaining('scrivi di nuovo la password di amico@example.com'), findsOneWidget);
      await tester.tap(find.text('Annulla'));
      await tester.pumpAndSettle();
      expect(backend.deleted, isEmpty);
      expect(find.text('Account eliminato.'), findsNothing);

      await openSettings(tester);
      await tester.ensureVisible(find.text('Elimina l’account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elimina l’account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elimina'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('password')), 'segreta1');
      await tester.tap(find.text('Conferma'));
      await tester.pumpAndSettle();
      expect(backend.reauths, ['password']);
      expect(backend.deleted, ['amico']);
      expect(find.text('Account eliminato.'), findsOneWidget);
    });

    testWidgets('wrong password and the forgotten one', (tester) async {
      final backend = await openProfilo(tester);
      await tester.tap(find.text('Accedi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accedi con email e password'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Password dimenticata?'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Scrivi prima la tua email'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('email')), 'amico@example.com');
      await tester.tap(find.text('Password dimenticata?'));
      await tester.pumpAndSettle();
      expect(backend.sent, ['password:amico@example.com']);

      await tester.enterText(find.byKey(const ValueKey('password')), 'sbagliata');
      await tester.tap(find.text('Accedi'));
      await tester.pumpAndSettle();
      expect(find.text('Email o password sbagliate.'), findsOneWidget);
      expect(find.byType(EmailLoginPage), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('password')), 'segreta1');
      await tester.tap(find.text('Accedi'));
      await tester.pumpAndSettle();
      expect(find.text('amico@example.com'), findsOneWidget);
      expect(find.byType(StatusNote), findsNothing); // all is well: nothing to say
    });
  });
}
