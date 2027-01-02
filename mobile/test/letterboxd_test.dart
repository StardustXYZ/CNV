import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/letterboxd.dart';
import 'package:cnv/data/models.dart';
import 'package:cnv/data/personal.dart';
import 'package:cnv/data/repository.dart';
import 'package:cnv/main.dart';
import 'package:cnv/pages/visti_page.dart';
import 'package:cnv/pages/account_page.dart';
import 'package:cnv/pages/profilo_page.dart';
import 'package:cnv/widgets/page_parts.dart';
import 'package:cnv/widgets/letterboxd_widgets.dart';

import 'personal_test.dart' show MemoryPersonal;
import 'widget_test.dart' show openProfileList, storeWith;

/// Films that left the cinemas, one without TMDB, and some seen ones. Today: 14/11/2026.
CnvData gone() => CnvData.fromJson({
      'generated_at': '2026-11-14T03:00+01:00',
      'cinemas': [
        {'slug': 'andromeda', 'name': 'Andromeda River', 'url': 'https://andromeda.example'},
        {'slug': 'garden', 'name': 'Cinema Garden', 'url': 'https://garden.example'},
      ],
      'films': [
        {'id': 1, 'title': 'Old, "the" film', 'tmdb': 101, 'year': 2026, 'status': 'uscito', 'left': '2026-11-01', 'genre': 'Horror'},
        {'id': 2, 'title': 'Nebula', 'tmdb': 102, 'year': 2025, 'status': 'uscito', 'genre': 'Fantascienza'},
        {'id': 3, 'title': 'Senza Tmdb', 'status': 'uscito'},
        {'id': 4, 'title': 'Still on', 'tmdb': 104, 'status': 'in_sala'},
        {'id': 5, 'title': 'Exported', 'tmdb': 105, 'status': 'uscito'},
      ],
      'shows': [],
      'coming': [],
      'merged': <String, dynamic>{},
      'not_updated': <String, dynamic>{},
    });

MemoryPersonal votes() => MemoryPersonal()
  ..votesById = {1: 'V', 2: 'S', 3: '?', 4: 'V', 5: 'V'}
  ..exported = {5: '2026-10-20'}
  ..seen = {2: const SeenInfo('2026-11-08', 'garden')};

void main() {
  group('lists and files', () {
    test('watchlist: V or ? films that left; without TMDB or already exported stay out of the file', () {
      final data = gone(), p = votes();
      expect(watchlistFilms(data, p).map((f) => f.id), [1, 3, 5]);
      expect(toExport(data, p).map((f) => f.id), [1]);
      expect(watchlistCsv(toExport(data, p)), 'tmdbID,Title,Year\n101,"Old, ""the"" film",2026\n');
    });

    test('seen films, the latest first, and the diary file with the day', () {
      final data = gone(), p = votes()
        ..votesById[4] = 'S'
        ..seen[4] = const SeenInfo('2026-11-12');
      expect(seenFilms(data, p).map((f) => f.id), [4, 2]);
      p.diary[4] = '2026-11-13';
      expect(toDiary(data, p).map((f) => f.id), [2]);
      expect(diaryCsv(toDiary(data, p), p.seen), 'tmdbID,Title,Year,WatchedDate\n102,Nebula,2025,2026-11-08\n');
    });

    test('statistics: months up to this one, cinemas and genres with the unknown ones last', () {
      final data = gone();
      final films = [for (final id in [1, 2, 3, 5]) data.filmsById[id]!];
      final seen = {
        1: const SeenInfo('2026-09-03', 'andromeda'),
        2: const SeenInfo('2026-11-08', 'garden'),
        3: const SeenInfo('2026-11-10'),
        5: const SeenInfo('2026-11-11', 'garden'),
      };
      final s = SeenStats.of(films, seen, data, '2026-11-14');
      expect(s.total, 4);
      expect(s.thisMonth, 3);
      expect(s.byMonth, [('Set 2026', 1), ('Ott 2026', 0), ('Nov 2026', 3)]);
      expect(s.byCinema, [('Cinema Garden', 2), ('Andromeda River', 1), (noCinema, 1)]);
      expect(s.topCinema, 'Cinema Garden');
      expect(s.byGenre, [('Fantascienza', 1), ('Horror', 1), (noGenre, 2)]);
      expect(s.topGenre, 'Fantascienza');
    });

    test('at most the last 12 months', () {
      final data = gone();
      final s = SeenStats.of([data.filmsById[1]!], {1: const SeenInfo('2024-01-05')}, data, '2026-11-14');
      expect(s.byMonth.length, 12);
      expect(s.byMonth.first, ('Dic 2025', 0));
    });

    test('marking imported and "Esporta di nuovo"', () async {
      final p = votes();
      await p.markExported([1], '2026-11-14');
      expect(p.exported[1], '2026-11-14');
      await p.exportAgain(1);
      expect(p.exported.containsKey(1), isFalse);
      await p.markDiary([2], '2026-11-14');
      expect(p.diary[2], '2026-11-14');
      await p.diaryAgain(2);
      expect(p.diary, isEmpty);
    });

    test('a ✓ from an old web copy without a day gets one when corrected', () async {
      final p = MemoryPersonal()..votesById = {2: 'S'};
      await p.setSeen(2, cinema: 'garden');
      expect(p.seen[2]!.date, isNull);
      await p.setSeen(2, date: '2026-11-01');
      expect(p.seen[2]!.date, '2026-11-01');
      expect(p.seen[2]!.cinema, 'garden');
    });
  });

  group('pages', () {
    late List<(String, String)> shared;

    setUp(() {
      shared = [];
      shareTextFile = (context, name, content, mime) async => shared.add((name, content));
    });

    Future<MemoryPersonal> open(WidgetTester tester, String page) async {
      tester.view.physicalSize = const Size(1080, 4200);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);
      final personal = votes();
      await tester.pumpWidget(CnvApp(store: await storeWith(LoadResult(gone(), offline: false)), personal: personal));
      await openProfileList(tester, page);
      return personal;
    }

    Future<void> onPc(WidgetTester tester, String page) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(CnvApp(store: await storeWith(LoadResult(gone(), offline: false)), personal: votes()));
      await openProfileList(tester, page);
    }

    testWidgets('Watchlist on a PC: the ticket on the left, the films and then the export on the right', (tester) async {
      await onPc(tester, 'Watchlist');
      final ticket = tester.getRect(find.byType(AccountTicket));
      final films = tester.getRect(find.text('USCITI DALLE SALE'));
      final export = tester.getRect(find.byType(ExportBox));
      expect(ticket.right, lessThan(films.left));
      expect(films.bottom, lessThan(export.top));
      expect(find.text('Già esportati (1)'), findsOneWidget);
    });

    testWidgets('Watchlist: the file, the films without TMDB, and the ones already exported', (tester) async {
      final personal = await open(tester, 'Watchlist');
      final page = find.byType(ProfiloPage);
      expect(find.descendant(of: page, matching: find.text('USCITI DALLE SALE')), findsOneWidget);
      expect(find.descendant(of: page, matching: find.text('OLD, "THE" FILM')), findsOneWidget);
      expect(find.descendant(of: page, matching: find.byWidgetPredicate((w) => w is Icon && w.semanticLabel == 'Voglio vederlo')), findsOneWidget);
      expect(find.descendant(of: page, matching: find.textContaining('1 film senza abbinamento TMDB non è nel file')), findsOneWidget);
      expect(find.descendant(of: page, matching: find.text('Già esportati (1)')), findsOneWidget);

      await tester.tap(find.text('File CSV'));
      await tester.pump();
      expect(shared.single.$1, 'letterboxd_watchlist_2026-11-14.csv');
      expect(shared.single.$2, contains('101,"Old, ""the"" film",2026'));

      await tester.ensureVisible(find.text('Importati'));
      await tester.tap(find.text('Importati'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sì, importati'));
      await tester.pumpAndSettle();
      expect(personal.exported[1], '2026-11-14');
      expect(find.text('Già esportati (2)'), findsOneWidget);
      expect(find.text('File CSV'), findsNothing);

      await tester.tap(find.text('Già esportati (2)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Esporta di nuovo').first);
      await tester.pumpAndSettle();
      expect(personal.exported.containsKey(1), isFalse);
      expect(find.text('USCITI DALLE SALE'), findsOneWidget);
    });

    testWidgets('Visti: a day before 2000, from a restored copy, can be corrected', (tester) async {
      final personal = await open(tester, 'Visti');
      await personal.setSeen(2, date: '1999-12-31');
      await tester.pumpAndSettle();
      final day = find.text('31 dic 1999');
      await tester.scrollUntilVisible(day, 300,
          scrollable: find.descendant(of: find.byType(ProfiloPage), matching: find.byType(Scrollable)).first);
      await tester.ensureVisible(day);
      await tester.pumpAndSettle();
      await tester.tap(day);
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
    });

    testWidgets('Visti on a PC: the ticket on the left; the numbers, the list and the export on the right', (tester) async {
      await onPc(tester, 'Visti');
      final ticket = tester.getRect(find.byType(AccountTicket));
      final stats = tester.getRect(find.byType(SeenStatsView));
      final list = tester.getRect(find.text('ELENCO'));
      expect(ticket.right, lessThan(stats.left));
      expect(stats.bottom, lessThan(list.top));
      expect(list.bottom, lessThan(tester.getRect(find.byType(ExportBox)).top));
    });

    testWidgets('a long list: "da esportare" goes down to the export, under the films', (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final many = CnvData.fromJson({
        'generated_at': '2026-11-14T03:00+01:00',
        'cinemas': const [],
        'films': [
          for (var i = 1; i <= 120; i++) {'id': i, 'title': 'Film $i', 'status': 'uscito', 'tmdb': 1000 + i},
        ],
        'shows': const [],
        'coming': const [],
        'settings': const {},
      });
      final personal = MemoryPersonal()..votesById = {for (var i = 1; i <= 120; i++) i: 'S'};
      await tester.pumpWidget(CnvApp(store: await storeWith(LoadResult(many, offline: false)), personal: personal));
      await openProfileList(tester, 'Visti');
      expect(find.byType(ExportBox), findsNothing); // so far down that it is not built
      expect(find.byType(CardRow).evaluate().length, lessThan(20));
      await tester.scrollUntilVisible(find.text('120 da esportare'), 200,
          scrollable: find.descendant(of: find.byType(ProfiloPage), matching: find.byType(Scrollable)).first);
      await tester.tap(find.text('120 da esportare'));
      await tester.pumpAndSettle();
      expect(find.text('120 film per il diario di Letterboxd').hitTestable(), findsOneWidget);
      expect(find.text('File CSV').hitTestable(), findsOneWidget);
    });

    testWidgets('Visti: statistics, the diary file, and the cinema corrected', (tester) async {
      final personal = await open(tester, 'Visti');
      final page = find.byType(ProfiloPage);
      expect(find.descendant(of: page, matching: find.text('1 film per il diario di Letterboxd')), findsOneWidget);
      expect(find.text('Per mese'), findsNothing); // the bars are closed
      await tester.tap(find.text('Statistiche per mese, cinema e genere'));
      await tester.pumpAndSettle();
      expect(find.text('Per mese'), findsOneWidget);
      await tester.tap(find.text('Statistiche per mese, cinema e genere'));
      await tester.pumpAndSettle();
      expect(find.descendant(of: page, matching: find.byType(SeenStatsView)), findsOneWidget);
      expect(find.descendant(of: page, matching: find.text('cinema più frequentato')), findsOneWidget);

      await tester.tap(find.text('File CSV'));
      await tester.pump();
      expect(shared.single.$2, 'tmdbID,Title,Year,WatchedDate\n102,Nebula,2025,2026-11-08\n');

      await tester.scrollUntilVisible(find.text('8 nov'), 300,
          scrollable: find.descendant(of: page, matching: find.byType(Scrollable)).first);
      final cinema = find.descendant(of: page, matching: find.text('Garden')).last;
      await tester.ensureVisible(cinema);
      await tester.pumpAndSettle();
      await tester.tap(cinema);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Andromeda River').last);
      await tester.pumpAndSettle();
      expect(personal.seen[2]!.cinema, 'andromeda');
      expect(personal.seen[2]!.date, '2026-11-08');

      // Closing the list of the cinemas changes nothing, "Non indicato" takes it away
      await tester.tap(find.descendant(of: page, matching: find.text('Andromeda River')).last);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(personal.seen[2]!.cinema, 'andromeda');
      await tester.tap(find.descendant(of: page, matching: find.text('Andromeda River')).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Non indicato').last);
      await tester.pumpAndSettle();
      expect(personal.seen[2]!.cinema, isNull);
      expect(personal.seen[2]!.date, '2026-11-08');

      await tester.ensureVisible(find.text('Importati'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Importati'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sì, importati'));
      await tester.pumpAndSettle();
      expect(personal.diary[2], '2026-11-14');
      expect(find.text('Già nel diario'), findsOneWidget);
    });

    testWidgets('empty pages say when films will appear', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(CnvApp(store: await storeWith(LoadResult(gone(), offline: false)), personal: MemoryPersonal()));
      await openProfileList(tester, 'Watchlist');
      expect(find.textContaining('Nessun film da esportare per ora.'), findsOneWidget);
      await openProfileList(tester, 'Visti');
      expect(find.textContaining('Nessun film visto per ora.'), findsOneWidget);
    });
  });
}
