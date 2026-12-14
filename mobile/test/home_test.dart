import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/repository.dart';
import 'package:cnv/main.dart';
import 'package:cnv/pages/in_sala_page.dart';

import 'programme_test.dart' show sample;
import 'widget_test.dart' show storeWith;

void main() {
  testWidgets('a tap on the tab that is already open scrolls its page back to the top', (tester) async {
    // A short screen, so that "In sala" has to scroll
    tester.view.physicalSize = const Size(800, 700);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(CnvApp(store: await storeWith(LoadResult(sample(), offline: false))));

    final list = find.descendant(of: find.byType(InSalaPage), matching: find.byType(Scrollable)).first;
    double offset() => tester.state<ScrollableState>(list).position.pixels;

    await tester.drag(list, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(offset(), greaterThan(0)); // the page really scrolled

    final menu = find.byType(NavigationBar);
    await tester.tap(find.descendant(of: menu, matching: find.text('In sala')));
    await tester.pumpAndSettle();
    expect(offset(), 0);
    expect(tester.widget<NavigationBar>(menu).selectedIndex, 0); // still on the same page
  });

  testWidgets('on a wide screen the menu is at the top and In sala has the filters open beside the films', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(CnvApp(store: await storeWith(LoadResult(sample(), offline: false))));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Voto'), findsOneWidget); // the filters, without opening them
    expect(find.text('CLAYFACE'), findsOneWidget);

    await tester.tap(find.text('In uscita'));
    await tester.pumpAndSettle();
    expect(find.byType(InSalaPage), findsNothing);
    // In uscita: the calendar and the list by date together, without choosing
    expect(find.text('Elenco'), findsNothing);
    expect(find.text('L'), findsOneWidget); // Monday, at the top of the calendar
  });
}
