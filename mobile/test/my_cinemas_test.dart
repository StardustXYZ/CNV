import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/models.dart';
import 'package:cnv/data/my_cinemas.dart';
import 'package:cnv/data/personal.dart';
import 'package:cnv/data/programme.dart';
import 'package:cnv/data/repository.dart';
import 'package:cnv/data/storage.dart';
import 'package:cnv/main.dart';
import 'package:cnv/pages/film_page.dart';

import 'programme_test.dart' show sample;
import 'widget_test.dart' show openProfileList, openSettings, FakeRepository, phoneView;

/// Wednesday 23/12/2026, made just after midnight. Out today at the Garden, on the 25th at
/// the Citrigno and at the Andromeda; another film only at the Garden.
CnvData christmas({String status = 'in_sala'}) => CnvData.fromJson({
      'generated_at': '2026-12-23T00:20:00',
      'cinemas': [
        for (final c in ['andromeda', 'citrigno', 'garden']) {'slug': c, 'name': 'Cinema $c', 'url': ''},
      ],
      'films': [
        {'id': 1, 'title': 'Natale', 'status': status, 'since': '2026-12-23'},
        {'id': 2, 'title': 'Solo Garden', 'status': 'in_uscita'},
        {'id': 3, 'title': 'Annunciato', 'status': 'in_sala', 'since': '2026-12-20'},
        {'id': 4, 'title': 'Finito', 'status': 'in_sala', 'last_seen': '2026-12-20'},
      ],
      'shows': [
        {'f': 1, 'c': 'garden', 'd': '2026-12-23', 't': '21:00'},
        {'f': 1, 'c': 'citrigno', 'd': '2026-12-25', 't': '21:00'},
        {'f': 1, 'c': 'andromeda', 'd': '2026-12-25', 't': '18:00'},
        {'f': 3, 'c': 'garden', 'd': '2026-12-24', 't': '18:00'},
      ],
      'coming': [
        {'f': 2, 'c': 'garden', 'd': '2026-12-30'},
        {'f': 3, 'c': 'citrigno', 'd': '2026-12-31'},
      ],
    });

void main() {
  final now = DateTime(2026, 12, 23, 10);

  group('only the cinemas followed', () {
    test('none off: the very same data', () {
      final data = christmas();
      expect(identical(data.following(const {}), data), isTrue);
    });

    test('a film already out elsewhere is still to come, on the day of my cinemas', () {
      final mine = christmas().following({'garden'});
      final p = Programme.build(mine, now);
      final film = mine.filmsById[1]!;
      expect(p.isInUscita(film), isTrue);
      expect([for (final r in p.cinemaReleases(film)) (r.cinema, r.date)],
          [('andromeda', '2026-12-25'), ('citrigno', '2026-12-25')]);
      final after = Programme.build(mine, DateTime(2026, 12, 25, 10));
      expect(after.isInSala(film), isTrue);
      expect(after.inSalaSince(film), '2026-12-25');
    });

    test('the first day of a film still to come is the one of my cinemas', () {
      expect(christmas(status: 'in_uscita').following({'garden'}).filmsById[1]!.since, '2026-12-25');
      expect(christmas(status: 'in_uscita').following({'andromeda'}).filmsById[1]!.since, '2026-12-23');
    });

    test('out elsewhere and only announced here: to come', () {
      final mine = christmas().following({'garden'});
      expect(Programme.build(mine, now).inUscita.map((f) => f.title), containsAll(['Natale', 'Annunciato']));
    });

    test('a film only in the cinemas off is not there, a finished one stays', () {
      final mine = christmas().following({'garden'});
      expect(mine.filmsById.containsKey(2), isFalse);
      expect(mine.filmsById.containsKey(4), isTrue);
      expect(mine.cinemas.map((c) => c.slug), ['andromeda', 'citrigno']);
    });

    test('a film already in my cinemas stays in theaters', () {
      final mine = sample().following({'garden'});
      final p = Programme.build(mine, DateTime(2026, 11, 14, 20));
      expect(p.inSala.map((f) => f.title), ['Clayface']);
      expect(p.inSalaSince(mine.filmsById[1]!), '2026-11-05');
      expect(mine.sitePages[4]!.keys, ['andromeda']);
      expect(mine.notUpdated, isEmpty);
    });

    group('with the days of each cinema in the file', () {
      CnvData returning(Map<String, List<String?>> at, {String status = 'in_sala'}) => CnvData.fromJson({
            'generated_at': '2026-12-23T00:30+01:00',
            'settings': {'days_to_uscito': 7, 'days_to_uscito_evento': 3},
            'cinemas': [
              for (final c in ['citrigno', 'garden']) {'slug': c, 'name': 'Cinema $c', 'url': ''},
            ],
            'films': [
              {'id': 1, 'title': 'Torna', 'status': status, 'since': '2026-10-01', 'at': at},
            ],
            'shows': [
              {'f': 1, 'c': 'garden', 'd': '2026-12-23', 't': '21:00'},
              {'f': 1, 'c': 'citrigno', 'd': '2026-12-28', 't': '21:00'},
            ],
          });
      Film fromCitrigno(Map<String, List<String?>> at, {String status = 'in_sala'}) =>
          returning(at, status: status).following({'garden'}).filmsById[1]!;

      test('shown here a few days ago, and again on Monday: it never left', () {
        final film = fromCitrigno({'citrigno': ['2026-12-10', '2026-12-18'], 'garden': ['2026-10-01', '2026-12-23']});
        expect([film.status, film.since], ['in_sala', '2026-12-10']);
      });

      test('shown here two months ago, and again on Monday: it comes back', () {
        final film = fromCitrigno({'citrigno': ['2026-10-10', '2026-10-20'], 'garden': ['2026-10-01', '2026-12-23']});
        expect([film.status, film.since], ['in_uscita', '2026-10-10']);
      });

      test('never shown here: its first day is the one of my cinemas', () {
        for (final status in ['in_sala', 'in_uscita']) {
          final film = fromCitrigno({'citrigno': ['2026-12-28', null], 'garden': ['2026-10-01', '2026-12-23']}, status: status);
          expect([film.status, film.since], ['in_uscita', '2026-12-28']);
        }
      });

      test('days written badly are left out, as in a file without them', () {
        final data = CnvData.fromJson({
          'generated_at': '2026-12-23T00:30+01:00',
          'cinemas': [],
          'films': [
            {'id': 1, 'title': 'A', 'status': 'in_sala', 'at': 'x'},
            {'id': 2, 'title': 'B', 'status': 'in_sala', 'at': {'garden': 'x', 'citrigno': [], 'unical': ['2026-12-01', 5]}},
          ],
          'shows': [],
        });
        expect(data.films.length, 2);
        expect(data.filmsById[1]!.at, isEmpty);
        expect(data.filmsById[2]!.at, {'unical': ('2026-12-01', null)});
      });
    });

    test('all off, as when a cinema is removed from CNV: everything is shown', () {
      final data = christmas();
      expect(identical(data.following({'andromeda', 'citrigno', 'garden'}), data), isTrue);
    });
  });

  group('the choice on the device', () {
    test('is found again at the next start', () async {
      final storage = MemoryStorage();
      expect(await MyCinemas(storage: storage).choose({'garden'}), isTrue);
      final again = MyCinemas(storage: storage);
      await again.load();
      expect(again.hidden, {'garden'});
    });

    test('nothing saved, or a damaged file: all followed', () async {
      for (final text in [null, 'x', '3', '{"hidden": 5}']) {
        final storage = MemoryStorage();
        if (text != null) storage.texts['cinema.json'] = text;
        final cinemas = MyCinemas(storage: storage);
        await cinemas.load();
        expect(cinemas.hidden, isEmpty, reason: text);
      }
    });

    test('a phone without room: the choice holds, and it says it was not saved', () async {
      final cinemas = MyCinemas(storage: _FullStorage());
      expect(await cinemas.choose({'garden'}), isFalse);
      expect(cinemas.hidden, {'garden'});
    });

    test('the data store follows it', () async {
      final store = DataStore(FakeRepository(LoadResult(christmas(), offline: false)), clock: () => now);
      await store.refresh();
      var told = 0;
      store.addListener(() => told++);
      await store.myCinemas.choose({'garden'});
      expect(told, 1);
      expect(store.mine!.cinemas, hasLength(2));
      expect(store.data!.cinemas, hasLength(3));
    });
  });

  group('the pages', () {
    Future<DataStore> open(WidgetTester tester, {Map<int, String> votes = const {}}) async {
      phoneView(tester);
      final store = DataStore(FakeRepository(LoadResult(sample(), offline: false)), clock: () => DateTime(2026, 11, 14, 20));
      await store.refresh();
      final personal = PersonalStore(storage: MemoryStorage());
      for (final e in votes.entries) {
        await personal.toggleVote(e.key, e.value, today: '2026-11-14');
      }
      await tester.pumpWidget(CnvApp(store: store, personal: personal));
      return store;
    }

    Future<void> page(WidgetTester tester, String name) async {
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(name)));
      await tester.pumpAndSettle();
    }

    testWidgets('Profilo turns a cinema off, and In sala follows', (tester) async {
      final store = await open(tester);
      expect(find.text('HOPE'), findsOneWidget);
      await page(tester, 'Profilo');
      await openSettings(tester);
      // The arrows are in a column, with or without a value before them
      final arrows = [for (final e in find.byIcon(Icons.chevron_right).evaluate()) tester.getCenter(find.byWidget(e.widget)).dx];
      expect(arrows.toSet().length, 1, reason: '$arrows');
      await tester.tap(find.text('Tutti e 2'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(SwitchListTile, 'Cinema Garden'));
      await tester.pumpAndSettle();
      expect(store.myCinemas.hidden, isEmpty); // not before Salva

      // The last one stays on
      final last = tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Andromeda River'));
      expect(last.onChanged, isNull);
      await tester.tap(find.text('Salva'));
      await tester.pumpAndSettle();
      expect(store.myCinemas.hidden, {'garden'});
      expect(find.text('1 su 2'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await page(tester, 'In sala');
      expect(find.text('CLAYFACE'), findsOneWidget);
      expect(find.text('HOPE'), findsNothing);
      expect(find.textContaining('Garden'), findsNothing);
    });

    testWidgets('a V only in a cinema off is in Watchlist, and its page says why', (tester) async {
      final store = await open(tester, votes: {2: 'V', 1: 'V'});
      await store.myCinemas.choose({'garden'});
      await openProfileList(tester, 'Watchlist');
      expect(find.bySemanticsLabel(RegExp('non nei tuoi cinema', caseSensitive: false)), findsWidgets);
      expect(find.text('HOPE'), findsOneWidget);
      expect(find.text('CLAYFACE'), findsNothing);

      await tester.tap(find.text('HOPE'));
      await tester.pumpAndSettle();
      expect(find.byType(FilmPage), findsOneWidget);
      expect(find.textContaining('Nessuno spettacolo nei tuoi cinema'), findsOneWidget);
      expect(find.textContaining('Garden'), findsNothing);
    });

    testWidgets('all followed: no extra part in Watchlist', (tester) async {
      await open(tester, votes: {2: 'V'});
      await openProfileList(tester, 'Watchlist');
      expect(find.text('HOPE'), findsNothing);
    });

    testWidgets('the cinema chosen as filter is let go when it is turned off', (tester) async {
      final store = await open(tester);
      await tester.tap(find.text('Filtri'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cinema: Tutti i cinema'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cinema Garden').last);
      await tester.tap(find.text('Mostra gli spettacoli'));
      await tester.pumpAndSettle();
      expect(find.text('Cinema: Tutti i cinema'), findsNothing);
      await store.myCinemas.choose({'garden'});
      await tester.pumpAndSettle();
      expect(find.text('Cinema: Tutti i cinema'), findsOneWidget);
    });
  });
}

class _FullStorage extends MemoryStorage {
  @override
  Future<void> write(String name, String text) async => throw Exception('no room');
}
