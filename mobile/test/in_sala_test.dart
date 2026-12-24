import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/film_lists.dart';
import 'package:cnv/data/models.dart';
import 'package:cnv/data/repository.dart';
import 'package:cnv/main.dart';
import 'package:cnv/pages/in_sala_page.dart';
import 'package:cnv/widgets/film_widgets.dart';

import 'programme_test.dart' show sample;
import 'widget_test.dart' show storeWith;

/// Saturday 14/11/2026 at 20:00 (see sample() in programme_test.dart).
Future<void> openApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 4200); // tall: the whole page is built
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(CnvApp(store: await storeWith(LoadResult(sample(), offline: false))));
}

/// Opens the filters.
Future<void> openFilters(WidgetTester tester) async {
  await tester.tap(find.text('Filtri'));
  await tester.pumpAndSettle();
}

/// Closes the filters, back to the films.
Future<void> showFilms(WidgetTester tester) async {
  await tester.tap(find.textContaining('Mostra '));
  await tester.pumpAndSettle();
}

/// The vertical list of the In sala page (the pages side by side scroll too).
Finder pageList() => find.descendant(of: find.byType(InSalaPage), matching: find.byType(Scrollable)).first;

void main() {
  test('titles are found without accents, case or punctuation, also by the cinema title', () {
    const film = Film(id: 1, title: 'Città perduta', rawTitle: 'CITTA\' PERDUTA (V.O.)', status: 'in_sala');
    expect(titleMatches(film, 'citta'), isTrue);
    expect(titleMatches(film, 'PERDUTA v.o'), isTrue);
    expect(titleMatches(film, 'hope'), isFalse);
    expect(titleMatches(film, '  '), isTrue);
  });

  testWidgets('cards: the films of today first, then the ones of the next days, times with their sala', (tester) async {
    await openApp(tester);

    expect(find.text('OGGI IN SALA'), findsOneWidget);
    expect(find.text('Sabato 14 novembre · 1 film in 2 cinema'), findsOneWidget);
    expect(tester.getTopLeft(find.text('CLAYFACE')).dy, lessThan(tester.getTopLeft(find.text('HOPE')).dy));
    expect(find.text('In sala dal 13 novembre'), findsOneWidget);
    expect(find.text('PROSSIMI SPETTACOLI: DOMANI'), findsOneWidget); // Hope
    expect(find.widgetWithText(TimePill, '21:00'), findsOneWidget);
    expect(find.widgetWithText(TimePill, 'Sala 1 · 14+'), findsOneWidget);
    expect(find.text('18:00'), findsNothing); // already started
    expect(find.text('Andromeda River'), findsOneWidget);
    expect(find.textContaining("non ha risposto il sito di Cinema Garden"), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Non più in programmazione (1)'), 300, scrollable: pageList());
    await tester.tap(find.text('Non più in programmazione (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Frankie'), findsOneWidget);
    expect(find.textContaining('uscito dalle sale dal 17 novembre se non ricompare'), findsOneWidget);
  });

  testWidgets('filters by title, genre and cinema', (tester) async {
    await openApp(tester);

    await tester.enterText(find.byType(TextField), 'hop');
    await tester.pumpAndSettle();
    expect(find.text('HOPE'), findsOneWidget);
    expect(find.text('CLAYFACE'), findsNothing);
    expect(find.text('1 film'), findsOneWidget);
    await tester.tap(find.text('Togli filtri'));
    await tester.pumpAndSettle();
    expect(find.text('CLAYFACE'), findsOneWidget);

    await openFilters(tester);
    await tester.tap(find.text('Genere: Tutti i generi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Horror').last);
    await tester.pumpAndSettle();
    await showFilms(tester);
    expect(find.text('CLAYFACE'), findsOneWidget);
    expect(find.text('HOPE'), findsNothing);
    await tester.tap(find.text('Togli filtri'));
    await tester.pumpAndSettle();

    // A cinema: only its films and shows, and no "no longer programmed" list
    await openFilters(tester);
    await tester.tap(find.text('Cinema: Tutti i cinema'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cinema Garden').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mostra gli spettacoli'));
    await tester.pumpAndSettle();
    await showFilms(tester);
    expect(find.text('Andromeda River'), findsNothing);
    expect(find.text('20:30'), findsOneWidget);
    expect(find.textContaining('Non più in programmazione'), findsNothing);
  });

  testWidgets('"Quando" and "Solo V.O." keep only those shows, marked under the time', (tester) async {
    await openApp(tester);
    expect(find.text('Sala 1 · 14+'), findsOneWidget); // Clayface at Andromeda, 21:00
    expect(find.text('Sala B · V.O.'), findsOneWidget); // Hope tomorrow at the Garden

    await openFilters(tester);
    await tester.tap(find.text('Solo V.O.'));
    await tester.pumpAndSettle();
    expect(find.text('Mostra 1 film'), findsOneWidget);
    await showFilms(tester);
    expect(find.text('HOPE'), findsOneWidget);
    expect(find.text('CLAYFACE'), findsNothing);
    expect(find.text('1 film'), findsOneWidget);
    expect(find.textContaining('Non più in programmazione'), findsNothing);
    await tester.tap(find.text('Togli filtri'));
    await tester.pumpAndSettle();

    await openFilters(tester);
    await tester.tap(find.text('Prima delle 18'));
    await tester.pumpAndSettle();
    await showFilms(tester);
    // Clayface tomorrow at 17:00, Hope only at 21:15: left out
    expect(find.text('CLAYFACE'), findsOneWidget);
    expect(find.text('17:00'), findsOneWidget);
    expect(find.text('21:00'), findsNothing);
    expect(find.text('HOPE'), findsNothing);
  });

  testWidgets('the row of the days: the films and shows of the chosen one', (tester) async {
    await openApp(tester);
    expect(find.text('Mer'), findsNothing); // Wednesday 16/12: only Avengers, not in theaters yet
    await tester.tap(find.text('Dom'));
    await tester.pumpAndSettle();
    expect(find.text('DOMANI IN SALA'), findsOneWidget);
    expect(find.text('Domenica 15 novembre · 2 film in 2 cinema'), findsOneWidget);
    expect(find.text('17:00'), findsOneWidget); // Clayface tomorrow
    expect(find.text('21:00'), findsNothing);
    expect(find.textContaining('PROSSIMI SPETTACOLI'), findsNothing);
    expect(find.textContaining('Non più in programmazione'), findsNothing);

    await tester.tap(find.text('Oggi'));
    await tester.pumpAndSettle();
    expect(find.text('OGGI IN SALA'), findsOneWidget);
  });

  testWidgets('when today is over: said under the title, and the films of the next days', (tester) async {
    tester.view.physicalSize = const Size(1080, 4200); // tall: the whole page is built
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(CnvApp(
        store: await storeWith(LoadResult(sample(), offline: false), now: DateTime(2026, 11, 14, 23))));
    expect(find.text('Sabato 14 novembre · nessun altro spettacolo oggi'), findsOneWidget);
    expect(find.text('HOPE'), findsOneWidget);
    expect(find.text('PROSSIMI SPETTACOLI: DOMANI'), findsWidgets);
  });

  testWidgets('no film in theaters at all', (tester) async {
    final empty = CnvData.fromJson({'generated_at': '2026-11-14T03:00+01:00'});
    await tester.pumpWidget(CnvApp(store: await storeWith(LoadResult(empty, offline: false))));
    expect(find.text('Nessun film in programmazione.'), findsOneWidget);
  });

  testWidgets('the next film coming out opens In uscita', (tester) async {
    await openApp(tester);
    await tester.scrollUntilVisible(find.text('Avengers'), 300, scrollable: pageList());
    expect(find.text('IN USCITA'), findsOneWidget);
    await tester.tap(find.text('Avengers'));
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 1);
  });

  test('the town is split from the name of a cinema', () {
    const cinema = Cinema(slug: 'tieri', name: 'Cinema Teatro Italia A. Tieri (Cosenza)', url: '');
    expect(cinema.nameOnly, 'Cinema Teatro Italia A. Tieri');
    expect(cinema.city, 'Cosenza');
    expect(const Cinema(slug: 'x', name: 'Andromeda River', url: '').city, isNull);
  });

  testWidgets('the film page: every show by cinema and day', (tester) async {
    await openApp(tester);

    await tester.tap(find.text('CLAYFACE'));
    await tester.pumpAndSettle();
    expect(find.text('SPETTACOLI'), findsOneWidget);
    expect(find.text('IN SALA DAL 5 NOVEMBRE'), findsOneWidget);
    expect(find.text('2026 · Horror · 1h 40m'), findsNothing); // no year in the sample
    expect(find.text('Horror · 1h 40m'), findsOneWidget);
    // Today: Garden first (its first show is earlier), then Andromeda
    expect(tester.getTopLeft(find.text('Cinema Garden')).dy, lessThan(tester.getTopLeft(find.text('Andromeda River')).dy));
    expect(find.text('21:00'), findsOneWidget);
    expect(find.text('→22:50'), findsOneWidget); // 100 minutes + 10
    expect(find.text('17:00'), findsNothing);
    // Tomorrow: only Andromeda
    await tester.tap(find.text('Dom'));
    await tester.pumpAndSettle();
    expect(find.text('17:00'), findsOneWidget);
    expect(find.text('21:00'), findsNothing);
    expect(find.text('Cinema Garden'), findsNothing);

    // No plot or credits from TMDB: nothing shown
    expect(find.textContaining('Regia', findRichText: true), findsNothing);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('HOPE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('HOPE'));
    await tester.pumpAndSettle();
    expect(find.text('Regia: Ada Rossi', findRichText: true), findsOneWidget);
    expect(find.text('Con: Uno Primo, Due Secondo', findRichText: true), findsOneWidget);
    expect(find.textContaining('In un villaggio sperduto'), findsOneWidget);
    // A long plot: a few lines, then all of it
    final plot = find.textContaining('In un villaggio sperduto');
    expect(tester.widget<Text>(plot).maxLines, 4);
    await tester.tap(find.text('Altro'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(plot).maxLines, isNull);
    expect(find.text('Meno'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Non più in programmazione (1)'), 300, scrollable: pageList());
    await tester.tap(find.text('Non più in programmazione (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Frankie'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nessuno spettacolo in programma.'), findsOneWidget);
  });
}
