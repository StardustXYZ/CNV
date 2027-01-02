import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:cnv/data/models.dart';
import 'package:cnv/data/repository.dart';
import 'package:cnv/home.dart';
import 'package:cnv/main.dart';
import 'package:cnv/pages/account_page.dart';
import 'package:cnv/pages/in_uscita_page.dart';
import 'package:cnv/pages/settings_page.dart';
import 'package:cnv/widgets/page_parts.dart';
import 'package:cnv/pages/profilo_page.dart';

import 'programme_test.dart' show sample;

/// A data source without network or files: [result] null means "no connection, no copy".
class FakeRepository extends DataRepository {
  FakeRepository(this.result) : super(client: MockClient((_) async => http.Response('', 500)));

  LoadResult? result;

  @override
  Future<LoadResult> load() async => result ?? (throw Exception('offline'));

  @override
  Future<CnvData?> readSaved() async => null;
}

/// A phone screen (the cards are tall: on the default 800x600 the second one is not built).
void phoneView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 4200); // tall: the whole page is built
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
}

Future<DataStore> storeWith(LoadResult? result, {DateTime? now}) async {
  final store = DataStore(FakeRepository(result), clock: () => now ?? DateTime(2026, 11, 14, 20));
  await store.refresh();
  return store;
}

/// Profilo, and there its list with this name ("Watchlist" or "Visti").
Future<void> openProfileList(WidgetTester tester, String name) async {
  await tester.tap(find.text('Profilo').hitTestable().last);
  await tester.pumpAndSettle();
  await tester.tap(find.descendant(of: find.byType(SegmentedChoice<bool>), matching: find.text(name)).hitTestable());
  await tester.pumpAndSettle();
}

/// The gear of Profilo, if the settings are not open yet.
Future<void> openSettings(WidgetTester tester) async {
  if (find.byType(SettingsPage).evaluate().isNotEmpty) return;
  await tester.tap(find.byIcon(Icons.settings_outlined));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('title, the three pages in the menu and the data status', (tester) async {
    phoneView(tester);
    await tester.pumpWidget(CnvApp(store: await storeWith(LoadResult(sample(), offline: false))));

    expect(find.text('CNV'), findsOneWidget);
    expect(find.text('Chi ni vidimu?'), findsOneWidget);
    final menu = find.byType(NavigationBar);
    expect(cnvPages.length, 3);
    for (final page in cnvPages) {
      expect(find.descendant(of: menu, matching: find.text(page.label)), findsOneWidget);
    }
    final made = sample().generatedAt.toLocal();
    expect(find.text('Dati aggiornati il ${made.day}/${made.month} alle ${made.hour.toString().padLeft(2, '0')}:00'),
        findsOneWidget);
    expect(find.text('CLAYFACE'), findsOneWidget); // "In sala" first, with its films
    expect(find.text('HOPE'), findsOneWidget);
  });

  testWidgets('the menu and a swipe change the page', (tester) async {
    await tester.pumpWidget(CnvApp(store: await storeWith(LoadResult(sample(), offline: false))));
    final menu = find.byType(NavigationBar);

    await tester.tap(find.descendant(of: menu, matching: find.text('In uscita')));
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationBar>(menu).selectedIndex, 1);

    // Finger to the left: the next page, and the menu follows
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1500);
    await tester.pumpAndSettle();
    expect(find.byType(ProfiloPage), findsOneWidget);
    expect(tester.widget<NavigationBar>(menu).selectedIndex, 2);

    await tester.fling(find.byType(PageView), const Offset(400, 0), 1500);
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationBar>(menu).selectedIndex, 1);
  });

  testWidgets('a tap goes straight to a page: one change of the menu, and the page in between is not built', (tester) async {
    phoneView(tester);
    await tester.pumpWidget(CnvApp(store: await storeWith(LoadResult(sample(), offline: false))));
    await tester.pumpAndSettle();
    final menu = find.byType(NavigationBar);
    final built = <String>[], chosen = <int>{};
    debugOnRebuildDirtyWidget = (e, _) => built.add('${e.widget.runtimeType}');
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    await tester.tap(find.descendant(of: menu, matching: find.text('Profilo')));
    for (var t = 0; t < 400; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
      chosen.add(tester.widget<NavigationBar>(menu).selectedIndex);
      expect(find.byType(InUscitaPage, skipOffstage: false), findsNothing);
    }
    debugOnRebuildDirtyWidget = null;
    expect(chosen, {2}); // it used to go 4, 1, 2, 3, 4
    expect(built, isNot(contains('HomeShell')));
    expect(built, isNot(contains('InSalaPage')));
  });

  testWidgets('a page left and opened again is as it was', (tester) async {
    phoneView(tester);
    await tester.pumpWidget(CnvApp(store: await storeWith(LoadResult(sample(), offline: false))));
    final menu = find.byType(NavigationBar);
    await tester.tap(find.descendant(of: menu, matching: find.text('In uscita')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calendario'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: menu, matching: find.text('In sala')));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: menu, matching: find.text('In uscita')));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Mese successivo'), findsOneWidget);
  });

  testWidgets('saved copy and old data are pointed out', (tester) async {
    await tester.pumpWidget(CnvApp(store: await storeWith(LoadResult(sample(), offline: true))));
    expect(find.text('Senza connessione · copia del 14/11'), findsOneWidget);

    // A new screen (key): the app never swaps its data source, the test does
    await tester.pumpWidget(CnvApp(key: UniqueKey(), store: await storeWith(LoadResult(sample(), offline: false), now: DateTime(2026, 11, 16))));
    await tester.pump();
    expect(find.text('Dati di 2 giorni fa · ↻'), findsOneWidget);

    await tester.pumpWidget(CnvApp(key: UniqueKey(), store: await storeWith(LoadResult(sample(), offline: false), now: DateTime(2026, 11, 15, 12))));
    await tester.pump();
    expect(find.text('Dati di ieri · ↻'), findsOneWidget);
  });

  testWidgets('no data at all: the message, and "Riprova" when the network is back', (tester) async {
    phoneView(tester);
    final repository = FakeRepository(null);
    final store = DataStore(repository, clock: () => DateTime(2026, 11, 14, 20));
    await store.refresh();
    await tester.pumpWidget(CnvApp(store: store));
    expect(find.textContaining('Non riesco a scaricare i dati'), findsOneWidget);

    // The menu works all the same: Profilo has its own things to show
    await tester.tap(find.text('Profilo'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(AccountTicket), findsOneWidget);
    await openSettings(tester);
    expect(find.text('Privacy'), findsOneWidget);
    expect(find.textContaining('Non riesco a scaricare i dati'), findsNothing);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('In sala'));
    await tester.pumpAndSettle();

    repository.result = LoadResult(sample(), offline: false);
    await tester.tap(find.text('Riprova'));
    await tester.pumpAndSettle();
    expect(find.text('CLAYFACE'), findsOneWidget);
  });
}
