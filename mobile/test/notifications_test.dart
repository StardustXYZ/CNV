import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cnv/widgets/vote_buttons.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/account.dart';
import 'package:cnv/data/notifications.dart';
import 'package:cnv/data/repository.dart';
import 'package:cnv/data/storage.dart';
import 'package:cnv/main.dart';
import 'package:cnv/widgets/page_parts.dart';

import 'account_test.dart' show FakeBackend;
import 'personal_test.dart' show MemoryPersonal;
import 'programme_test.dart' show sample;
import 'widget_test.dart' show openSettings, storeWith;

/// Android and FCM as the tests want them.
class FakePush implements PushBackend {
  bool granted = false;
  bool allow = true; // what the user answers to the permission question
  int asked = 0;
  String? currentToken = 'tok-1';
  final refresh = StreamController<String>.broadcast();
  final messages = StreamController<String>.broadcast();

  @override
  Future<bool> requestPermission() async {
    asked++;
    granted = granted || allow;
    return granted;
  }

  @override
  Future<bool> hasPermission() async => granted;

  @override
  Future<String?> token() async => currentToken;

  bool offline = false;
  int dropped = 0;

  @override
  Future<void> deleteToken() async {
    if (offline) throw Exception('SERVICE_NOT_AVAILABLE');
    dropped++;
    currentToken = 'tok-nuovo-$dropped';
  }

  @override
  Stream<String> tokenRefresh() => refresh.stream;

  @override
  Stream<String> foreground() => messages.stream;
}

Future<void> settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<(AccountStore, NotificationStore)> signedIn(FakeBackend backend, FakePush push) async {
  final account = AccountStore(backend);
  final store = NotificationStore(account, backend, push, phoneId: () async => 'telefono-prova', storage: MemoryStorage());
  await account.signInWithGoogle(); // "capo", admitted
  await settle();
  return (account, store);
}

/// The choice of "capo" takes long to arrive.
class _SlowBackend extends FakeBackend {
  final answer = Completer<void>();

  @override
  Future<String?> notifyMode(String uid) async {
    if (uid == 'capo') await answer.future;
    return super.notifyMode(uid);
  }
}

void main() {
  test('the choice of an account that signed out meanwhile changes nothing for the next one', () async {
    final backend = _SlowBackend()..notify['capo'] = 'all'..notify['amico'] = 'v';
    final push = FakePush()..granted = true;
    final account = AccountStore(backend);
    final store = NotificationStore(account, backend, push, phoneId: () async => 'telefono-prova', storage: MemoryStorage());
    await account.signInWithGoogle();
    await settle();
    expect(store.loading, isTrue);
    await account.signOut();
    await settle();
    expect(store.loading, isFalse); // nobody's choice to wait for

    await account.signInWithEmail('amico@example.com', 'segreta1');
    await settle();
    backend.answer.complete();
    await settle();
    expect(store.mode, 'v');
    expect(backend.phones['capo'] ?? const {}, isEmpty);
    expect(backend.phones['amico'], {'telefono-prova': 'tok-1'});
  });

  test('off until turned on; turning them on asks the permission and registers the phone', () async {
    final backend = FakeBackend(), push = FakePush();
    final (_, store) = await signedIn(backend, push);
    expect(store.mode, 'off');
    expect(store.ready, isTrue);
    expect(push.asked, 0);

    await store.setMode('v');
    expect(push.asked, 1);
    expect(store.mode, 'v');
    expect(backend.notify['capo'], 'v');
    expect(backend.phones['capo'], {'telefono-prova': 'tok-1'});

    await store.setMode('off');
    expect(backend.notify['capo'], 'off');
    expect(backend.phones['capo'], isEmpty);
  });

  test('permission refused: the choice stays off, with a message', () async {
    final backend = FakeBackend(), push = FakePush()..allow = false;
    final (_, store) = await signedIn(backend, push);
    await store.setMode('all');
    expect(store.mode, 'off');
    expect(store.problem, contains('permesso'));
    expect(backend.phones['capo'], isNull);
    expect(backend.notify['capo'], isNull);
  });

  test('signed in again: the saved choice comes back and the phone is registered without asking', () async {
    final backend = FakeBackend()..notify['capo'] = 'all';
    final push = FakePush()..granted = true;
    final (_, store) = await signedIn(backend, push);
    expect(store.mode, 'all');
    expect(push.asked, 0);
    expect(backend.phones['capo'], {'telefono-prova': 'tok-1'});
  });

  test('a new phone without the permission: chosen again, then registered', () async {
    final backend = FakeBackend()..notify['capo'] = 'v';
    final push = FakePush(); // not granted yet
    final (_, store) = await signedIn(backend, push);
    expect(store.mode, 'off');
    expect(store.problem, contains('scegli di nuovo'));
    expect(backend.phones['capo'], isNull);
    await store.setMode('v');
    expect(push.asked, 1);
    expect(backend.phones['capo'], {'telefono-prova': 'tok-1'});
    expect(store.mode, 'v');
    expect(store.problem, isNull);
  });

  test('a new token is saved; signing out removes the phone but keeps the choice', () async {
    final backend = FakeBackend(), push = FakePush();
    final (account, store) = await signedIn(backend, push);
    await store.setMode('all');
    push.refresh.add('tok-2');
    await settle();
    expect(backend.phones['capo'], {'telefono-prova': 'tok-2'});

    await account.signOut();
    await settle();
    expect(backend.phones['capo'], isEmpty);
    expect(backend.notify['capo'], 'all');
    expect(store.mode, 'off');
    expect(store.ready, isFalse);
  });

  test('signing out without connection: the token is cancelled as soon as possible', () async {
    final backend = FakeBackend(), push = FakePush(), storage = MemoryStorage();
    Future<String> id() async => 'telefono-prova';
    final account = AccountStore(backend);
    final store = NotificationStore(account, backend, push, phoneId: id, storage: storage);
    await account.signInWithGoogle();
    await settle();
    await store.setMode('v');

    backend.offline = push.offline = true;
    await account.signOut();
    await settle();
    expect(account.user, isNull);
    expect(push.dropped, 0);
    store.dispose();

    // The app opens again with the connection: the old token no longer works
    push.offline = backend.offline = false;
    NotificationStore(AccountStore(backend), backend, push, phoneId: id, storage: storage);
    await settle();
    expect(push.dropped, 1);
    NotificationStore(AccountStore(backend), backend, push, phoneId: id, storage: storage);
    await settle();
    expect(push.dropped, 1); // once is enough
  });

  test('signing out when the account was never reached: the phone is taken off anyway', () async {
    final backend = FakeBackend()..offline = true;
    backend.phones['capo'] = {'telefono-prova': 'tok-1'}; // registered the day before
    final push = FakePush();
    final (account, _) = await signedIn(backend, push);
    expect(account.admission, Admission.error);
    backend.offline = false;
    await account.signOut();
    expect(backend.phones['capo'], isEmpty);
  });

  test('nobody else registers with a token still to cancel', () async {
    final backend = FakeBackend(), push = FakePush()..offline = true;
    final storage = MemoryStorage()..texts['codice-da-annullare.txt'] = 'si';
    final account = AccountStore(backend);
    final store = NotificationStore(account, backend, push, phoneId: () async => 'telefono-prova', storage: storage);
    await account.signInWithGoogle();
    await settle();
    await store.setMode('v');
    expect(store.problem, contains('connessione'));
    expect(backend.phones['capo'], isNull);
    push.offline = false;
    await store.setMode('v');
    expect(backend.phones['capo'], {'telefono-prova': 'tok-nuovo-1'});
  });

  test('"Ultimi giorni" alone keeps the phone registered; it goes only when both are off', () async {
    final backend = FakeBackend(), push = FakePush();
    final (_, store) = await signedIn(backend, push);
    await store.setLastDays(true);
    expect(push.asked, 1);
    expect(store.lastDays, isTrue);
    expect(store.mode, 'off');
    expect(backend.lastDaysOn['capo'], isTrue);
    expect(backend.phones['capo'], {'telefono-prova': 'tok-1'});

    await store.setMode('all');
    await store.setMode('off'); // the films new in theaters off: the last days still need the phone
    expect(backend.phones['capo'], {'telefono-prova': 'tok-1'});

    await store.setLastDays(false);
    expect(backend.lastDaysOn['capo'], isFalse);
    expect(backend.phones['capo'], isEmpty);
  });

  test('"Ultimi giorni" with the permission refused stays off', () async {
    final backend = FakeBackend(), push = FakePush()..allow = false;
    final (_, store) = await signedIn(backend, push);
    await store.setLastDays(true);
    expect(store.lastDays, isFalse);
    expect(store.problem, contains('permesso'));
    expect(backend.lastDaysOn['capo'], isNull);
  });

  test('signed in again with only "Ultimi giorni": it comes back and the phone is registered', () async {
    final backend = FakeBackend()..lastDaysOn['capo'] = true;
    final push = FakePush()..granted = true;
    final (account, store) = await signedIn(backend, push);
    expect(store.lastDays, isTrue);
    expect(store.mode, 'off');
    expect(backend.phones['capo'], {'telefono-prova': 'tok-1'});
    push.refresh.add('tok-2');
    await settle();
    expect(backend.phones['capo'], {'telefono-prova': 'tok-2'});
    await account.signOut();
    await settle();
    expect(backend.phones['capo'], isEmpty);
    expect(backend.lastDaysOn['capo'], isTrue); // the choice stays in the account
  });

  test('e-mail not verified yet: nothing to choose', () async {
    final backend = FakeBackend()..accounts['estraneo@example.com'] = 'password';
    final account = AccountStore(backend);
    final store = NotificationStore(account, backend, FakePush(), phoneId: () async => 'telefono-prova', storage: MemoryStorage());
    await account.signInWithEmail('estraneo@example.com', 'password');
    await settle();
    expect(store.ready, isFalse);
    await store.setMode('all');
    expect(backend.notify, isEmpty);
  });

  testWidgets('the Notifiche choice in the Account box, and a notification with the app open', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    final backend = FakeBackend(), push = FakePush();
    final account = AccountStore(backend);
    await tester.pumpWidget(CnvApp(
      store: await storeWith(LoadResult(sample(), offline: false)),
      personal: MemoryPersonal(),
      account: account,
      notifications: NotificationStore(account, backend, push, phoneId: () async => 'telefono-prova', storage: MemoryStorage()),
      foreground: push.messages.stream,
    ));
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Profilo')));
    await tester.pumpAndSettle();
    await openSettings(tester);
    expect(find.text('Serve l’account'), findsOneWidget); // not signed in: the row asks to
    await tester.tap(find.text('Notifiche'));
    await tester.pumpAndSettle();
    expect(find.text('NOTIFICHE'), findsNothing);

    await tester.tap(find.text('Accedi con Google'));
    await tester.pumpAndSettle();
    expect(find.text('Serve l’account'), findsNothing);
    await tester.tap(find.text('Notifiche'));
    await tester.pumpAndSettle();
    expect(find.text('NOTIFICHE'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Solo i miei voglio vederlo'));
    await tester.pumpAndSettle();
    expect(backend.notify['capo'], 'v');
    expect(backend.phones['capo'], {'telefono-prova': 'tok-1'});

    await tester.tap(find.byWidgetPredicate((w) => w is TextWithBookmark && w.text == 'Ultimi giorni dei miei {V}'));
    await tester.pumpAndSettle();
    expect(backend.lastDaysOn['capo'], isTrue);
    await tester.tapAt(const Offset(200, 5)); // closes the sheet: the row shows the choice
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate((w) => w is TextWithBookmark && w.text == 'Solo i miei {V}'), findsOneWidget);

    push.messages.add('🎬 In sala: Hope\nHope');
    await tester.pumpAndSettle(); // it slides in from the top
    // At the top: the first line in bold, the rest under it; a tap closes it
    final notice = find.byType(NotificationNotice);
    expect(find.descendant(of: notice, matching: find.text('🎬 In sala: Hope')), findsOneWidget);
    expect(find.descendant(of: notice, matching: find.text('Hope')), findsOneWidget);
    await tester.tap(notice);
    await tester.pumpAndSettle();
    expect(notice, findsNothing);

    // Untouched, it goes away by itself after 8 seconds
    push.messages.add('Un\'altra');
    await tester.pumpAndSettle();
    expect(find.text('Un\'altra'), findsOneWidget);
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    expect(notice, findsNothing);
  });
}
