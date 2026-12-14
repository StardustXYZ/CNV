import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/repository.dart';
import 'package:cnv/main.dart';
import 'package:cnv/widgets/spring_sheet.dart';

import 'programme_test.dart' show sample;
import 'widget_test.dart' show storeWith;

/// Saturday 14/11/2026 (see sample() in programme_test.dart), at 20:00 unless said otherwise.
Future<void> openApp(WidgetTester tester, {DateTime? now}) async {
  tester.view.physicalSize = const Size(1080, 4200); // tall: the whole page is built
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(CnvApp(store: await storeWith(LoadResult(sample(), offline: false), now: now)));
}

Finder inMenu(Finder finder) => find.descendant(of: find.byType(SheetContainer), matching: finder);

Future<void> openMenu(WidgetTester tester) async {
  await tester.tap(find.text('Filtri'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Cinema: Tutti i cinema'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the choice of the cinema lists them with the films they still show today', (tester) async {
    await openApp(tester);
    await openMenu(tester);

    expect(inMenu(find.text('Andromeda River')), findsOneWidget);
    expect(inMenu(find.text('Cinema Garden')), findsOneWidget);
    // Clayface still today at both (21:00 and 20:30)
    expect(inMenu(find.textContaining('1 film ancora oggi')), findsNWidgets(2));
  });

  testWidgets('late in the evening the choice of the cinema does not count zero films', (tester) async {
    await openApp(tester, now: DateTime(2026, 11, 14, 23));
    await openMenu(tester);

    expect(inMenu(find.text('Cinema Garden')), findsOneWidget);
    expect(inMenu(find.textContaining('ancora oggi')), findsNothing);
  });

  testWidgets('cinema page: the films coming here, with the date at this cinema', (tester) async {
    await openApp(tester);
    await openMenu(tester);
    await tester.tap(find.byTooltip('Pagina di Cinema Garden'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Dune'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('IN ARRIVO QUI'), findsOneWidget);
    expect(find.text('Dal 18 dicembre'), findsOneWidget); // Avengers: the Garden's date, not Andromeda's
    expect(find.text('Data da definire'), findsOneWidget); // Dune
    expect(tester.getTopLeft(find.text('Avengers')).dy, lessThan(tester.getTopLeft(find.text('Dune')).dy));
  });

  testWidgets('cinema page: days in the calendar and the films of the chosen day', (tester) async {
    await openApp(tester);
    await openMenu(tester);
    await tester.tap(find.byTooltip('Pagina di Andromeda River'));
    await tester.pumpAndSettle();

    expect(find.text('ANDROMEDA RIVER'), findsOneWidget);
    expect(find.text('Oggi'), findsOneWidget);
    expect(find.text('Dom'), findsOneWidget);
    expect(find.text('16/12'), findsOneWidget); // Avengers in presale
    expect(find.text('CLAYFACE'), findsOneWidget);
    expect(find.text('21:00'), findsOneWidget);
    expect(find.textContaining('ecco quelli di'), findsNothing);

    await tester.tap(find.text('16/12'));
    await tester.pumpAndSettle();
    expect(find.text('AVENGERS'), findsOneWidget); // that day's show
    expect(find.text('Avengers'), findsOneWidget); // and "In arrivo qui"
    expect(find.text('20:30'), findsOneWidget);
    expect(find.text('CLAYFACE'), findsNothing);
  });

  testWidgets('when today is over, the next day with a notice', (tester) async {
    await openApp(tester, now: DateTime(2026, 11, 14, 23));
    await openMenu(tester);
    await tester.tap(find.byTooltip('Pagina di Andromeda River'));
    await tester.pumpAndSettle();

    expect(find.text('Oggi'), findsNothing);
    expect(find.text('Oggi non ci sono altri spettacoli: ecco quelli di domani.'), findsOneWidget);
    expect(find.text('17:00'), findsOneWidget);
  });

  testWidgets("a cinema whose site did not answer, and a cinema's name opening its page", (tester) async {
    await openApp(tester);
    await tester.tap(find.text('Cinema Garden').first); // on the Clayface card
    await tester.pumpAndSettle();
    expect(find.text('CINEMA GARDEN'), findsOneWidget);
    expect(find.textContaining('non ha risposto il sito di Cinema Garden'), findsOneWidget);
    expect(find.text('20:30'), findsOneWidget);
  });
}
