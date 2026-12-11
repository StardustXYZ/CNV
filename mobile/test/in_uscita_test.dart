import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/models.dart';
import 'package:cnv/data/programme.dart';
import 'package:cnv/data/repository.dart';
import 'package:cnv/main.dart';
import 'package:cnv/pages/film_page.dart';
import 'package:cnv/pages/in_uscita_page.dart';

import 'programme_test.dart' show sample;
import 'widget_test.dart' show storeWith;

/// Saturday 14/11/2026 at 20:00 (see sample() in programme_test.dart): Avengers from
/// 16/12 (presale at Andromeda, announced at the Garden for 18/12), Dune announced undated.
Future<void> openInUscita(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(CnvApp(store: await storeWith(LoadResult(sample(), offline: false))));
  await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('In uscita')));
  await tester.pumpAndSettle();
}

void main() {
  test('coming films: the soonest first, undated last, with the search', () {
    final programme = Programme.build(sample(), DateTime(2026, 11, 14, 20));
    final films = comingFilms(programme, '');
    expect([for (final c in films) (c.film.title, c.first)], [('Avengers', '2026-12-16'), ('Dune', null)]);
    expect([for (final c in comingFilms(programme, 'dun')) c.film.title], ['Dune']);
  });

  testWidgets("the film page links the film's page on each cinema site, the soonest first", (tester) async {
    await openInUscita(tester);
    tester.view.physicalSize = const Size(1080, 4200); // tall: the whole page is built
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
    await tester.tap(find.text('AVENGERS'));
    await tester.pumpAndSettle();

    final chips = find.descendant(of: find.byKey(const ValueKey('sites')), matching: find.bySubtype<FilledButton>());
    expect(find.text('SUI SITI DEI CINEMA'), findsOneWidget);
    final names = [
      for (final t in tester.widgetList<Text>(find.descendant(of: chips, matching: find.byType(Text)))) t.data,
    ];
    expect(names, ['Andromeda River', 'Cinema Garden']); // presale on 16/12, then announced for 18/12

    // A day far away: with its month
    expect(find.text('Mer'), findsOneWidget);
    expect(find.text('16/12'), findsOneWidget);
    expect(find.textContaining('In arrivo anche al Cinema Garden (dal 18 dicembre)', findRichText: true), findsOneWidget);

    // Dune has no page on any site: no section
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dune'));
    await tester.pumpAndSettle();
    expect(find.text('SUI SITI DEI CINEMA'), findsNothing);
  });

  test('a film that left without ever being shown says so', () {
    const never = Film(id: 9, title: 'Mai visto', status: 'uscito');
    const left = Film(id: 8, title: 'Visto', status: 'uscito', since: '2026-10-01', left: '2026-11-01');
    expect(FilmPage.statusLine(never, const [], '2026-11-14'), 'Non è arrivato in sala');
    expect(FilmPage.statusLine(left, const [], '2026-11-14'), 'Uscito dalle sale il 1 novembre');
  });

  testWidgets('the list: dates as headers, cinemas with their own date', (tester) async {
    await openInUscita(tester);

    expect(find.text('16'), findsOneWidget);
    expect(find.text('DIC'), findsOneWidget);
    expect(find.text('DATA DA DEFINIRE'), findsOneWidget);
    expect(tester.getTopLeft(find.text('AVENGERS')).dy, lessThan(tester.getTopLeft(find.text('Dune')).dy));
    // The Garden starts later than Andromeda
    expect(find.text('Cinema Garden · dal 18/12', findRichText: true), findsOneWidget);
    expect(find.text('Andromeda River', findRichText: true), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'aveng');
    await tester.pumpAndSettle();
    expect(find.text('Dune'), findsNothing);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('Nessun film in uscita con questo titolo.'), findsOneWidget);
  });

  testWidgets('the calendar: this month first, arrows up to the last release', (tester) async {
    await openInUscita(tester);
    await tester.tap(find.text('Calendario'));
    await tester.pumpAndSettle();

    expect(find.text('NOVEMBRE 2026'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    final previous = tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_left));
    expect(previous.onPressed, isNull); // nothing before this month
    expect(find.text('Nessun film in uscita questo mese.'), findsOneWidget);

    await tester.tap(find.byTooltip('Mese successivo'));
    await tester.pumpAndSettle();
    expect(find.text('DICEMBRE 2026'), findsOneWidget);
    expect(find.text('MERCOLEDÌ 16 DICEMBRE'), findsOneWidget); // the first day with films
    expect(find.text('1 film'), findsOneWidget);
    final next = tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_right));
    expect(next.onPressed, isNull); // no releases later

    await tester.tap(find.text('AVENGERS'));
    await tester.pumpAndSettle();
    expect(find.text('IN USCITA DAL 16 DICEMBRE'), findsOneWidget); // the film page
  });
}
