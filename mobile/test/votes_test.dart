import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/pages/film_page.dart';
import 'package:cnv/data/repository.dart';
import 'package:cnv/main.dart';
import 'package:cnv/pages/account_page.dart';
import 'package:cnv/widgets/page_parts.dart';
import 'package:cnv/theme.dart';
import 'package:cnv/pages/in_sala_page.dart';
import 'package:cnv/data/theme_choice.dart';
import 'package:cnv/pages/profilo_page.dart';
import 'package:cnv/widgets/spring_sheet.dart';
import 'package:cnv/widgets/vote_buttons.dart';

import 'personal_test.dart' show MemoryPersonal;
import 'programme_test.dart' show sample;
import 'widget_test.dart' show openSettings, storeWith;

/// Saturday 14/11/2026 at 20:00, with votes kept in memory.
Future<MemoryPersonal> openApp(WidgetTester tester, {Map<int, String> votes = const {}}) async {
  tester.view.physicalSize = const Size(1080, 4200); // tall: the whole page is built
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  final personal = MemoryPersonal()..votesById = {...votes};
  await tester.pumpWidget(CnvApp(store: await storeWith(LoadResult(sample(), offline: false)), personal: personal));
  return personal;
}

/// The vote buttons of a film's card in In sala.
Finder votesOf(String title) => find.descendant(
    of: find.ancestor(of: find.text(title.toUpperCase()), matching: find.byType(FilmCard)), matching: find.byType(VoteButtons));

Finder button(String title, String vote) => find.descendant(of: votesOf(title), matching: find.byIcon(voteIcons[vote]!));

/// The film titles listed by In sala.
List<String> titles(WidgetTester tester) =>
    [for (final c in tester.widgetList<FilmCard>(find.byType(FilmCard))) c.film.title];

/// Chooses a vote in the filters of In sala.
Future<void> filterByVote(WidgetTester tester, String label) async {
  await tester.tap(find.text('Filtri'));
  await tester.pumpAndSettle();
  // "Voglio vederlo" and "Indeciso" are only symbols: found by the words a screen reader says
  await tester.tap(find.ancestor(of: find.bySemanticsLabel(label), matching: find.byType(ChoiceChip)).first);
  await tester.pumpAndSettle();
  await tester.tap(find.textContaining('Mostra '));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('V and ? on a card; touching it again removes the vote', (tester) async {
    final personal = await openApp(tester);
    await tester.ensureVisible(button('Hope', 'V'));
    await tester.pumpAndSettle();
    await tester.tap(button('Hope', 'V'));
    await tester.pump();
    expect(personal.vote(2), 'V');
    await tester.tap(button('Hope', '?'));
    await tester.pump();
    expect(personal.vote(2), '?');
    await tester.tap(button('Hope', '?'));
    await tester.pump();
    expect(personal.vote(2), isNull);
  });

  testWidgets('a screen reader hears which vote a button is, and if it is on', (tester) async {
    final handle = tester.ensureSemantics();
    await openApp(tester, votes: {2: 'V'});
    await tester.ensureVisible(find.descendant(of: votesOf('Hope'), matching: find.byIcon(Icons.bookmark)));
    await tester.pumpAndSettle();
    SemanticsNode node(String words) =>
        tester.getSemantics(find.descendant(of: votesOf('Hope'), matching: find.bySemanticsLabel(words)).first);
    expect(node('Voglio vederlo'),
        containsSemantics(label: 'Voglio vederlo', isButton: true, isSelected: true, hasTapAction: true));
    expect(node('Indeciso'), containsSemantics(label: 'Indeciso', isButton: true, isSelected: false, hasTapAction: true));
    handle.dispose();
  });

  testWidgets('✓ asks where it was seen, among the cinemas that show it', (tester) async {
    final personal = await openApp(tester);
    await tester.ensureVisible(button('Hope', 'S'));
    await tester.pumpAndSettle();
    await tester.tap(button('Hope', 'S'));
    await tester.pumpAndSettle();
    final sheet = find.byType(SheetContainer);
    expect(find.descendant(of: sheet, matching: find.text("DOVE L'HAI VISTO?")), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('Cinema Garden')), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('Andromeda River')), findsNothing); // Hope is only at the Garden
    await tester.tap(find.descendant(of: sheet, matching: find.text('Cinema Garden')));
    await tester.pumpAndSettle();
    expect(personal.vote(2), 'S');
    expect(personal.seen[2]!.date, '2026-11-14');
    expect(personal.seen[2]!.cinema, 'garden');
    expect(find.text('14 novembre · Cinema Garden'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Visto il 14 novembre · Cinema Garden')), findsWidgets);
  });

  testWidgets('"Salta" keeps the ✓ without a cinema', (tester) async {
    final personal = await openApp(tester);
    await tester.ensureVisible(button('Clayface', 'S'));
    await tester.pumpAndSettle();
    await tester.tap(button('Clayface', 'S'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salta, senza cinema'));
    await tester.pumpAndSettle();
    expect(personal.vote(1), 'S');
    expect(personal.seen[1]!.cinema, isNull);
    expect(find.text('14 novembre'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Visto il 14 novembre')), findsWidgets);
  });

  testWidgets('In sala filters the films by vote', (tester) async {
    await openApp(tester, votes: {1: 'V'});
    expect(titles(tester), ['Clayface', 'Hope']);
    await filterByVote(tester, 'Voglio vederlo');
    expect(titles(tester), ['Clayface']);
    await filterByVote(tester, 'Da votare');
    expect(titles(tester), ['Hope']);
    await filterByVote(tester, 'Indeciso');
    expect(titles(tester), isEmpty);
    expect(find.text('Nessun film in sala con questi filtri.'), findsOneWidget);
    await tester.tap(find.text('Togli filtri'));
    await tester.pump();
    expect(titles(tester), ['Clayface', 'Hope']);
  });

  testWidgets('a vote given on the film page shows up on the card too', (tester) async {
    final personal = await openApp(tester);
    await tester.tap(find.descendant(of: find.byType(FilmCard), matching: find.text('CLAYFACE')));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(VoteButtons).last, matching: find.byIcon(voteIcons['V']!)));
    await tester.pump();
    expect(personal.vote(1), 'V');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await filterByVote(tester, 'Voglio vederlo');
    expect(titles(tester), ['Clayface']);
  });

  testWidgets('the Profilo page counts the votes and offers the copy', (tester) async {
    await openApp(tester, votes: {1: 'V', 2: 'V', 5: 'S'});
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Profilo')));
    await tester.pumpAndSettle();
    final page = find.byType(AccountTicket);
    expect(find.descendant(of: page, matching: find.text('2')), findsOneWidget);
    expect(find.descendant(of: page, matching: find.text('0')), findsOneWidget);
    expect(find.descendant(of: page, matching: find.text('1')), findsOneWidget);
    // The same colours as the vote buttons
    expect(tester.widget<Text>(find.descendant(of: page, matching: find.text('2'))).style!.color, voteColors['V']);
    expect(tester.widget<Text>(find.descendant(of: page, matching: find.text('1'))).style!.color, voteColors['S']);

    await openSettings(tester);
    await tester.ensureVisible(find.text('Copia dei voti'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copia dei voti'));
    await tester.pumpAndSettle();
    expect(find.text('Salva'), findsOneWidget);
    expect(find.text('Ripristina'), findsOneWidget);
  });

  testWidgets('Profilo on a PC: the ticket on the left, the films on the right, the settings in a column', (tester) async {
    await openApp(tester, votes: {1: 'V'});
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profilo'));
    await tester.pumpAndSettle();
    final ticket = tester.getRect(find.byType(AccountTicket));
    final lists = tester.getRect(find.byType(SegmentedChoice<bool>));
    expect(ticket.right, lessThan(lists.left));
    await openSettings(tester);
    expect(find.text('Privacy'), findsOneWidget);
    final row = tester.getRect(find.ancestor(of: find.text('Privacy'), matching: find.byType(RowGroup)));
    expect(row.width, lessThanOrEqualTo(720));
    expect(row.center.dx, 700);
  });

  testWidgets('the film page on a PC: the film on the left, the shows on the right', (tester) async {
    await openApp(tester);
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(FilmCard), matching: find.text('CLAYFACE')));
    await tester.pumpAndSettle();
    final page = find.byType(FilmPage);
    final votes = tester.getCenter(find.descendant(of: page, matching: find.byType(VoteButtons)));
    final shows = tester.getCenter(find.descendant(of: page, matching: find.text('SPETTACOLI')));
    expect(votes.dx, lessThan(shows.dx));
    expect(shows.dy, lessThan(votes.dy));
  });

  testWidgets('Profilo: a theme picked changes the colours and the app stays on Profilo', (tester) async {
    addTearDown(() => CnvColors.palette = cnvPalettes.first);
    await openApp(tester);
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Profilo')));
    await tester.pumpAndSettle();
    expect(CnvColors.palette.id, 'sipario');
    await openSettings(tester);
    await tester.ensureVisible(find.text('Colori'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Colori'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.bySemanticsLabel('Tema Notte'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Tema Notte'));
    await tester.pumpAndSettle();
    expect(CnvColors.accent, cnvPalettes.firstWhere((p) => p.id == 'notte').accent);
    expect(find.text('COLORI'), findsNothing); // the sheet is closed
    expect(find.byType(ProfiloPage), findsOneWidget);
    await openSettings(tester);
    expect(find.text('Notte'), findsOneWidget);

    // The longest names fit whole on a narrow phone (in the real font: the one of the tests is twice as wide)
    final font = File('assets/fonts/Inter-400.ttf').readAsBytesSync();
    await tester.runAsync((FontLoader('Inter')..addFont(Future.value(ByteData.sublistView(font)))).load);
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    await tester.pumpAndSettle();
    for (final p in cnvPalettes) {
      unawaited(ThemeScope.of(tester.element(find.byType(ProfiloPage, skipOffstage: false))).choose(p.id)); // no Android here to answer
      await tester.pumpAndSettle();
      await openSettings(tester);
      final name = tester.renderObject<RenderParagraph>(find.descendant(of: find.text(p.name), matching: find.byType(RichText)));
      expect(name.didExceedMaxLines, isFalse, reason: p.name);
      expect(name.size.width, greaterThanOrEqualTo(name.getMaxIntrinsicWidth(double.infinity)), reason: p.name);
    }
    expect(find.byType(ProfiloPage, skipOffstage: false), findsOneWidget);
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme!.scaffoldBackgroundColor, CnvColors.background);
  });
}
