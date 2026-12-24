import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/account.dart';
import 'package:cnv/data/cinema_requests.dart';
import 'package:cnv/pages/account_page.dart';
import 'package:cnv/theme.dart';
import 'package:cnv/widgets/cinema_request_sheet.dart';

import 'account_test.dart' show FakeBackend, FakeRequests;

void main() {
  test('the link: https is put in front, anything else is refused', () {
    expect(requestLink('www.moderno.it/film '), 'https://www.moderno.it/film');
    expect(requestLink('http://moderno.it'), 'https://moderno.it');
    expect(requestLink('HTTPS://moderno.it'), 'https://moderno.it');
    for (final bad in [
      'moderno', 'javascript:alert(1)', 'ftp://a.it', 'https://', 'a b.it', 'https://.it', 'https://a.', //
      'https://google.it@altro.it', 'https://moderno%2Eit', 'https://a.it/\u0007', 'https://a.it/${'x' * 300}',
    ]) {
      expect(requestLink(bad), isNull, reason: bad);
    }
  });

  test('the texts lose the invisible characters, the ids are ten', () {
    expect(cleanRequestText('  Santa\n Chiara\u202e\u0000 '), 'Santa Chiara');
    expect(cleanRequestText('Città è l’Odeon n° 2'), 'Città è l’Odeon n° 2');
    expect(freeRequestId([]), '1');
    expect(freeRequestId(['1', '3']), '2');
    expect(freeRequestId([for (var i = 1; i <= 10; i++) '$i']), isNull);
  });

  late FakeBackend backend;
  late AccountStore account;

  Future<void> open(WidgetTester tester, {bool signedIn = true, bool offline = false}) async {
    backend = FakeBackend();
    account = AccountStore(backend);
    addTearDown(account.dispose);
    backend.requests['capo'] = FakeRequests()..offline = offline;
    await tester.pumpWidget(AccountScope(
      store: account,
      child: MaterialApp(
        theme: cnvTheme(),
        home: Scaffold(
          body: Builder(
            builder: (context) =>
                TextButton(onPressed: () => openCinemaRequests(context), child: const Text('Manca un cinema?')),
          ),
        ),
      ),
    ));
    if (signedIn) await account.signInWithGoogle();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manca un cinema?'));
    await tester.pumpAndSettle();
  }

  Future<void> write(WidgetTester tester, String name, String town, [String link = '']) async {
    await tester.enterText(find.byKey(const ValueKey('Nome')), name);
    await tester.enterText(find.byKey(const ValueKey('Paese')), town);
    await tester.enterText(find.byKey(const ValueKey('Link del sito, se lo conosci')), link);
    await tester.ensureVisible(find.text('Manda la richiesta'));
    await tester.tap(find.text('Manda la richiesta'));
    await tester.pumpAndSettle();
  }

  testWidgets('without an account it asks to sign in, then the form is there', (tester) async {
    await open(tester, signedIn: false);
    expect(find.text('Manda la richiesta'), findsNothing);
    await tester.tap(find.text('Accedi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Accedi con Google'));
    await tester.pumpAndSettle();
    expect(find.text('Manda la richiesta'), findsOneWidget);
  });

  testWidgets('an e-mail not confirmed cannot ask', (tester) async {
    await open(tester, signedIn: false);
    await account.register('nuovo@example.com', 'segreta2');
    await tester.pumpAndSettle();
    expect(find.textContaining('conferma la tua email'), findsOneWidget);
    expect(find.text('Manda la richiesta'), findsNothing);
  });

  testWidgets('sent, listed and taken back', (tester) async {
    await open(tester);
    await write(tester, ' Cinema  Moderno ', 'Paola', 'moderno.it');
    final sent = backend.requests['capo']!.docs['1']!;
    expect((sent.name, sent.town, sent.url), ('Cinema Moderno', 'Paola', 'https://moderno.it'));
    expect(find.text('Richiesta mandata. Grazie!'), findsOneWidget);
    expect(find.text('Cinema Moderno · Paola'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const ValueKey('Nome'))).controller!.text, isEmpty);

    await write(tester, 'Odeon', 'Amantea');
    expect(backend.requests['capo']!.docs['2']!.url, isNull);

    await tester.ensureVisible(find.text('Ritira').first);
    await tester.tap(find.text('Ritira').first);
    await tester.pumpAndSettle();
    expect(backend.requests['capo']!.docs.keys, ['2']);
    expect(find.text('Cinema Moderno · Paola'), findsNothing);
  });

  testWidgets('what is missing is said, and nothing leaves', (tester) async {
    await open(tester);
    await write(tester, ' ', 'Paola');
    expect(find.text('Scrivi il nome del cinema.'), findsOneWidget);
    await write(tester, 'Moderno', '');
    expect(find.text('Scrivi in che paese si trova.'), findsOneWidget);
    await write(tester, 'Moderno', 'Paola', 'javascript:alert(1)');
    expect(find.textContaining('Il link non è valido'), findsOneWidget);
    expect(backend.requests['capo']!.docs, isEmpty);
  });

  testWidgets('no connection: the texts stay, and it can be tried again', (tester) async {
    await open(tester, offline: true);
    expect(find.textContaining('non si caricano'), findsOneWidget);
    final remote = backend.requests['capo']!..offline = false;
    await tester.tap(find.text('Riprova'));
    await tester.pumpAndSettle();
    remote.offline = true;
    await write(tester, 'Moderno', 'Paola');
    // Not known whether it arrived: it says so by asking to read again, with the texts kept
    expect(find.textContaining('non si caricano'), findsOneWidget);
    remote.offline = false;
    await tester.tap(find.text('Riprova'));
    await tester.pumpAndSettle();
    expect(find.text('Moderno'), findsOneWidget);
    expect(find.text('Ritira'), findsNothing);
  });

  testWidgets('the answer lost: the list says it is there', (tester) async {
    await open(tester);
    backend.requests['capo']!.answerLost = true;
    await write(tester, 'Moderno', 'Paola');
    expect(find.text('Moderno · Paola'), findsOneWidget);
    expect(find.textContaining('non mandata'), findsNothing);
  });

  testWidgets('taken by another phone meanwhile: neither is lost', (tester) async {
    await open(tester);
    final docs = backend.requests['capo']!.docs;
    docs['1'] = const CinemaRequest(id: '1', name: 'Moderno', town: 'Paola');
    await write(tester, 'Moderno', 'Paola', 'moderno.it'); // the same place, but with the link
    expect(find.text('Richiesta mandata. Grazie!'), findsNothing);
    expect(tester.widget<TextField>(find.byKey(const ValueKey('Nome'))).controller!.text, 'Moderno');
    docs['1'] = const CinemaRequest(id: '1', name: 'Odeon', town: 'Amantea');
    await tester.ensureVisible(find.text('Ritira'));
    await tester.tap(find.text('Ritira')); // it was the one of Moderno
    await tester.pumpAndSettle();
    expect(docs['1']!.name, 'Odeon');
    expect(find.text('Odeon · Amantea'), findsOneWidget);
  });

  testWidgets('another account does not find what the first was writing', (tester) async {
    await open(tester);
    final slow = backend.requests['capo']!.slow = Completer<void>();
    await tester.enterText(find.byKey(const ValueKey('Nome')), 'Moderno');
    await tester.enterText(find.byKey(const ValueKey('Paese')), 'Paola');
    await tester.ensureVisible(find.text('Manda la richiesta'));
    await tester.tap(find.text('Manda la richiesta'));
    await tester.pump();
    await account.signInWithEmail('amico@example.com', 'segreta1');
    await tester.pumpAndSettle();
    expect(find.text('Moderno'), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('Nome')), 'Odeon');
    slow.complete();
    await tester.pumpAndSettle();
    expect(find.text('Odeon'), findsOneWidget);
    expect(find.text('Richiesta mandata. Grazie!'), findsNothing);
    expect(backend.requests['amico']!.docs, isEmpty);
  });

  testWidgets('ten requests: no more until one is taken back', (tester) async {
    await open(tester, signedIn: false);
    backend.requests['capo']!.docs.addAll({
      for (var i = 1; i <= 10; i++) '$i': CinemaRequest(id: '$i', name: 'Cinema $i', town: 'Paola'),
    });
    await account.signInWithGoogle();
    await tester.pumpAndSettle();
    expect(find.text('Manda la richiesta'), findsNothing);
    await tester.ensureVisible(find.text('Ritira').at(4));
    await tester.tap(find.text('Ritira').at(4));
    await tester.pumpAndSettle();
    await write(tester, 'Nuovo', 'Paola');
    expect(backend.requests['capo']!.docs['5']!.name, 'Nuovo');
  });

  testWidgets('the keyboard does not cover the button', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Manda la richiesta'));
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(find.text('Manda la richiesta')).dy, lessThan(360));
    expect(tester.takeException(), isNull);
  });
}
