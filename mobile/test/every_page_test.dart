import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/account.dart';
import 'package:cnv/data/models.dart';
import 'package:cnv/data/notifications.dart';
import 'package:cnv/data/personal.dart';
import 'package:cnv/data/repository.dart';
import 'package:cnv/data/storage.dart';
import 'package:cnv/l10n/tr.dart';
import 'package:cnv/main.dart';
import 'package:cnv/pages/cinema_page.dart';
import 'package:cnv/pages/film_page.dart';
import 'package:cnv/pages/in_sala_page.dart';
import 'package:cnv/widgets/cinema_map.dart';

import 'account_test.dart' show FakeBackend;
import 'my_cinemas_page_test.dart' show BlankTiles;
import 'notifications_test.dart' show FakePush;
import 'widget_test.dart' show storeWith;

const _email = 'un.indirizzo.davvero.molto.lungo.da.scrivere@esempio-di-dominio.example.com';
const _long = 'Il lunghissimo e straordinariamente complicatissimo viaggio di Precipitevolissimevolmente';

/// Long titles, films without anything, films of each kind.
CnvData _crowded() => CnvData.fromJson({
      'generated_at': '2026-11-14T03:00+01:00',
      'cinemas': [
        {'slug': 'a', 'name': 'Cinema Multisala Andromeda River (Zumpano)', 'url': 'https://a.example', 'lat': 39.31, 'lon': 16.26},
        {'slug': 'b', 'name': 'Garden', 'url': ''},
      ],
      'films': [
        {
          'id': 1, 'title': _long, 'status': 'in_sala', 'since': '2026-11-14', 'event': true, 'runtime': 200, 'year': 2026,
          'genre': 'Documentario musicale', 'tmdb': 1, 'director': _long, 'cast': '$_long, $_long', 'plot': '$_long. ' * 9,
        },
        {'id': 2, 'title': 'Bent', 'status': 'in_sala', 'last_seen': '2026-11-12'},
        {'id': 3, 'title': _long, 'status': 'in_uscita', 'event': true},
        {'id': 4, 'title': _long, 'status': 'in_uscita'},
        for (var i = 10; i < 24; i++)
          {'id': i, 'title': '$_long $i', 'status': 'uscito', 'left': '2025-10-$i', if (i.isEven) 'tmdb': i, 'genre': 'Documentario musicale'},
      ],
      'shows': [
        for (var day = 14; day < 24; day++)
          for (final c in const ['a', 'b'])
            {'f': 1, 'c': c, 'd': '2026-11-$day', 't': '21:00', 's': 'Sala Grande $c', 'u': 'https://x', 'vo': true, 'age': 14},
        {'f': 3, 'c': 'a', 'd': '2027-01-20', 't': '21:00', 's': '', 'u': ''},
      ],
      'coming': [
        {'f': 3, 'c': 'b', 'd': '2027-02-20'},
        {'f': 4, 'c': 'a', 'd': null},
        {'f': 4, 'c': 'b', 'd': null},
      ],
      'pages': [
        {'f': 1, 'c': 'a', 'u': 'https://a.example/1'},
      ],
      'not_updated': {'a': '2026-11-13'},
    });

Future<PersonalStore> _votes() async {
  final p = PersonalStore(storage: MemoryStorage());
  for (var i = 10; i < 24; i++) {
    await p.toggleVote(i, i < 15 ? 'V' : 'S', today: '2026-11-13');
    if (i > 15) await p.setSeen(i, cinema: 'a');
  }
  await p.markExported([10], '2026-11-13');
  await p.markDiary([16], '2026-11-13');
  await p.toggleVote(1, 'S', today: '2026-11-13');
  await p.setSeen(1, cinema: 'a');
  return p;
}

void _speak(String language) {
  useLanguage([Locale(language)]);
  addTearDown(() => useLanguage([const Locale('it')]));
}

void main() {
  setUpAll(() async {
    // The real letters: those of the tests are all as wide as they are tall
    for (final (family, start) in const [('Inter', 'Inter-'), ('Big Shoulders Display', 'BigShoulders')]) {
      final loader = FontLoader(family);
      for (final file in Directory('assets/fonts').listSync().whereType<File>()) {
        final name = file.uri.pathSegments.last;
        if (name.startsWith(start) && name.endsWith('.ttf')) {
          loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
        }
      }
      await loader.load();
    }
  });

  const screens = {
    'small phone': Size(320, 600),
    'phone on its side': Size(740, 340),
    'PC': Size(1280, 800),
  };
  final cases = [
    for (final language in ['it', 'en'])
      for (final screen in screens.entries) (language, screen.key, screen.value),
  ];
  for (final (language, name, size) in cases) {
    testWidgets('every page fits on a $name, with long titles and big text ($language)', (tester) async {
      _speak(language);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2; // the app follows it up to 1.3
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      CinemaMap.testTiles = BlankTiles.new;
      addTearDown(() => CinemaMap.testTiles = null);
      final store = await storeWith(LoadResult(_crowded(), offline: false));
      await tester.pumpWidget(CnvApp(personal: await _votes(), store: store));
      await tester.pumpAndSettle();
      final problems = <String>[];
      void check(String page) {
        for (Object? e = tester.takeException(); e != null; e = tester.takeException()) {
          problems.add('$page: ${'$e'.split('\n').first}');
        }
      }

      /// To the bottom, so that everything is drawn, and back.
      Future<void> look(String page) async {
        check(page);
        final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).hitTestable();
        if (list.evaluate().isEmpty) return;
        final position = tester.state<ScrollableState>(list.last).position;
        for (var i = 0; i < 40 && position.pixels < position.maxScrollExtent; i++) {
          position.jumpTo((position.pixels + size.height / 2).clamp(0, position.maxScrollExtent));
          await tester.pump();
          check(page);
        }
        position.jumpTo(0);
        await tester.pumpAndSettle();
      }

      Future<void> back() async {
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await tester.pumpAndSettle();
      }

      Future<void> tap(Finder what) async {
        // Further down the page it may not be built yet
        for (var i = 0; i < 20 && what.evaluate().isEmpty; i++) {
          await tester.drag(find.byType(ListView).hitTestable().first, const Offset(0, -100));
          await tester.pumpAndSettle();
        }
        await tester.ensureVisible(what);
        await tester.pumpAndSettle();
        await tester.tap(what);
        await tester.pumpAndSettle();
      }

      await look('In sala');
      if (size.width < 900) {
        await tap(find.text(tr.filters));
        await look('In sala, filtri');
      }
      await tap(find.text('${tr.cinema}: ${tr.allCinemas}', findRichText: true));
      await look('scelta del cinema');
      await back();

      final context = tester.element(find.byType(InSalaPage));
      for (final id in [1, 2, 3, 4, 10]) {
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => FilmPage(film: store.data!.filmsById[id]!, store: store)),
        );
        await tester.pumpAndSettle();
        await look('scheda del film $id');
        await back();
      }
      for (final slug in ['a', 'b', 'chiuso']) {
        openCinema(context, slug, store);
        await tester.pumpAndSettle();
        await look('cinema $slug');
        await back();
      }

      Finder tab(String label) => find.text(label).hitTestable().last;
      await tap(tab(tr.tabSoon));
      await look('In uscita');
      if (size.width < 900) {
        await tap(find.text(tr.calendar));
        await look('calendario');
      }
      await tap(find.byTooltip(tr.nextMonth));
      await tap(find.byTooltip(tr.nextMonth));
      await look('calendario di gennaio');
      await tap(tab(tr.tabProfile));
      await look('Profilo, visti');
      await tap(find.text(tr.allStatistics));
      await look('Profilo, statistiche');
      await tap(find.text(tr.tabWatchlist));
      await look('Profilo, watchlist');
      await tap(find.byTooltip(tr.settings));
      await look('Impostazioni');
      for (final row in [tr.myCinemas, tr.colours, tr.votesCopy, tr.privacy, tr.infoSubtitle]) {
        await tap(find.text(row).last);
        await look('Impostazioni, $row');
        await back();
      }
      expect(problems, isEmpty);
    });

    testWidgets('the pages of the account fit on a $name ($language)', (tester) async {
      _speak(language);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final backend = FakeBackend()..accounts[_email] = 'segreta1';
      final account = AccountStore(backend);
      final notifications = NotificationStore(account, backend, FakePush(),
          phoneId: () async => 'telefono-prova', storage: MemoryStorage());
      await tester.pumpWidget(CnvApp(
        personal: await _votes(),
        account: account,
        notifications: notifications,
        store: await storeWith(LoadResult(_crowded(), offline: false)),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr.tabProfile).hitTestable().last);
      await tester.pumpAndSettle();
      final problems = <String>[];
      void check(String page) {
        for (Object? e = tester.takeException(); e != null; e = tester.takeException()) {
          problems.add('$page: ${'$e'.split('\n').first}');
        }
      }

      Future<void> tap(Finder what, String page) async {
        // Not built: it is further down the page, or, after half of the tries, further up
        for (var i = 0; i < 40 && what.evaluate().isEmpty; i++) {
          await tester.drag(find.byType(ListView).hitTestable().first, Offset(0, i < 15 ? -100 : 100));
          await tester.pumpAndSettle();
        }
        await tester.ensureVisible(what);
        await tester.pumpAndSettle();
        await tester.tap(what);
        await tester.pumpAndSettle();
        check(page);
      }

      check('Profilo senza account');
      await tap(find.widgetWithText(FilledButton, tr.signIn), 'foglio Accedi');
      await tap(find.text(tr.signInEmail), 'Accedi');
      await tap(find.text(tr.iAmNew), 'Crea un account');
      await tester.enterText(find.byKey(const ValueKey('email')), 'non-una-email');
      await tap(find.text(tr.createTheAccount), 'Crea un account, errore');
      await tap(find.text(tr.haveAccount), 'Accedi');
      await tester.enterText(find.byKey(const ValueKey('email')), _email);
      await tester.enterText(find.byKey(const ValueKey('password')), 'segreta1');
      await tap(find.widgetWithText(FilledButton, tr.signIn), 'e-mail da confermare');
      expect(find.text(tr.iConfirmed), findsOneWidget);

      backend.verifiedEmails.add(_email);
      await tap(find.text(tr.iConfirmed), 'Profilo con l’account');
      await tap(find.byTooltip(tr.settings), 'Impostazioni');
      await tap(find.text(tr.notifications), 'Notifiche');
      expect(find.text(tr.notifications.toUpperCase()), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      await tap(find.text(tr.myCinemas), 'I miei cinema');
      await tap(find.text(tr.missingCinema), 'Manca un cinema?');
      await tester.enterText(find.byKey(ValueKey(tr.fieldName)), 'Cinema Teatro Comunale di San Giovanni');
      await tester.enterText(find.byKey(ValueKey(tr.fieldTown)), 'San Giovanni in Fiore');
      await tap(find.text(tr.sendRequest), 'Manca un cinema?, mandata');
      expect(find.text(tr.takeBack), findsOneWidget);
      for (var i = 0; i < 2; i++) {
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await tester.pumpAndSettle();
      }
      await tap(find.text(tr.signOut), 'conferma di uscita');
      await tap(find.text(tr.cancel), 'Impostazioni');
      await tap(find.text(tr.deleteAccount), 'conferma di eliminazione');
      expect(problems, isEmpty);
    });
  }
}
