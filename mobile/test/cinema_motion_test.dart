import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/repository.dart';
import 'package:cnv/home.dart';
import 'package:cnv/main.dart';
import 'package:cnv/pages/in_sala_page.dart';
import 'package:cnv/pages/profilo_page.dart';
import 'package:cnv/pages/visti_page.dart';
import 'package:cnv/theme.dart';
import 'package:cnv/widgets/cinema_motion.dart';

import 'programme_test.dart' show sample;
import 'widget_test.dart' show phoneView, storeWith;

/// The app asks for less motion.
Widget still(Widget child) =>
    Builder(builder: (context) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child));

void main() {
  test('the curtain of every theme has the colour of its icon', () {
    final icons = File('tools/crea_icone.py').readAsStringSync();
    for (final p in cnvPalettes) {
      final name = p.id == 'sipario' ? 'SIPARIO = ' : '"${p.id}": ';
      final rgb = RegExp('$name\\(0x(..), 0x(..), 0x(..), 255\\)').firstMatch(icons)!;
      expect(p.velvet, Color(int.parse('FF${rgb[1]}${rgb[2]}${rgb[3]}', radix: 16)), reason: p.id);
    }
  });

  testWidgets('the curtain opens in 0.8 seconds, once, without stopping the taps', (tester) async {
    phoneView(tester);
    await tester.pumpWidget(CnvApp(store: await storeWith(LoadResult(sample(), offline: false))));
    expect(find.byType(OpeningCurtain), findsOneWidget);
    await tester.tap(find.text('Profilo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(OpeningCurtain), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump();
    expect(find.byType(OpeningCurtain), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(ProfiloPage), findsOneWidget);
  });

  testWidgets('no curtain when the phone asks for less motion', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(CnvApp(store: await storeWith(LoadResult(sample(), offline: false))));
    await tester.pump();
    expect(find.byType(OpeningCurtain), findsNothing);
  });

  testWidgets('the count of the leader only after a second, and still with less motion', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: cnvTheme(), home: const Scaffold(body: LoadingMessage())));
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.byType(FilmLeader), findsNothing);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Scarico gli orari dei cinema'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text('2'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.text('1'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.text('3'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(theme: cnvTheme(), home: still(const Scaffold(body: FilmLeader()))));
    await tester.pumpAndSettle(); // it would never settle if it kept counting
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('"Esce oggi" with the clapperboard only on the films that open today', (tester) async {
    phoneView(tester);
    await tester.pumpWidget(CnvApp(
      store: await storeWith(LoadResult(sample(), offline: false), now: DateTime(2026, 11, 13, 12)),
    ));
    await tester.pumpAndSettle();
    Finder inCard(String title, Finder what) =>
        find.descendant(of: find.ancestor(of: find.text(title), matching: find.byType(FilmCard)), matching: what);
    expect(inCard('HOPE', find.text('Esce oggi')), findsOneWidget);
    expect(inCard('HOPE', find.textContaining('In sala dal')), findsNothing);
    expect(inCard('CLAYFACE', find.text('Esce oggi')), findsNothing);
    expect(inCard('CLAYFACE', find.text('In sala dal 5 novembre')), findsOneWidget);
  });

  group('pull to refresh', () {
    late Completer<void> fresh;
    late int asked;

    Future<TestGesture> pull(WidgetTester tester, double by, {bool lessMotion = false}) async {
      fresh = Completer();
      asked = 0;
      final page = ClapRefresh(
        onRefresh: () {
          asked++;
          return fresh.future;
        },
        child: ListView(
          physics: const ClampingScrollPhysics(),
          children: [for (var i = 0; i < 40; i++) SizedBox(height: 50, child: Text('riga $i'))],
        ),
      );
      await tester.pumpWidget(MaterialApp(theme: cnvTheme(), home: Scaffold(body: lessMotion ? still(page) : page)));
      final finger = await tester.startGesture(const Offset(300, 100));
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(Offset(0, by / 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      return finger;
    }

    double top(WidgetTester tester) => tester.getTopLeft(find.text('riga 0')).dy;

    testWidgets('the page makes room for the clapperboard until the data is here', (tester) async {
      final finger = await pull(tester, 250);
      expect(top(tester), greaterThan(40));
      await finger.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(asked, 1);
      expect(top(tester), 84);
      final stick = tester.widget<Clapper>(find.byType(Clapper)).open;
      final beats = <double>[];
      for (var i = 0; i < 18; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        beats.add(stick.value);
      }
      expect(beats, contains(greaterThan(0.8))); // it opens and it shuts: a clap
      expect(beats, contains(0));

      fresh.complete();
      await tester.pumpAndSettle();
      expect(top(tester), 0);
      expect(asked, 1);
    });

    testWidgets('a short pull does nothing and closes by itself', (tester) async {
      final finger = await pull(tester, 60);
      await finger.up();
      await tester.pumpAndSettle();
      expect(asked, 0);
      expect(top(tester), 0);
    });

    testWidgets('with less motion the clapperboard is still', (tester) async {
      final finger = await pull(tester, 250, lessMotion: true);
      await finger.up();
      await tester.pumpAndSettle(); // it would never settle if it kept clapping
      expect(asked, 1);
      fresh.complete();
      await tester.pumpAndSettle();
      expect(top(tester), 0);
    });
  });

  group('the seats of Visti', () {
    Future<void> hall(WidgetTester tester, int films) async {
      await tester.pumpWidget(MaterialApp(
        theme: cnvTheme(),
        home: Scaffold(body: CinemaSeats(key: UniqueKey(), films: [for (var i = 1; i <= films; i++) 'Film $i'])),
      ));
      await tester.pumpAndSettle();
    }

    int seats(WidgetTester tester) => find
        .descendant(of: find.byType(CinemaSeats), matching: find.byType(TweenAnimationBuilder<double>))
        .evaluate()
        .length;

    testWidgets('one for each film, and a new row when the last one is full', (tester) async {
      await hall(tester, 9);
      expect(seats(tester), 10);
      expect(find.byType(Tooltip), findsNWidgets(9));
      await hall(tester, 10);
      expect(seats(tester), 20);
      await hall(tester, 23);
      expect(seats(tester), 30);
    });

    testWidgets('a tap says which film it is', (tester) async {
      await hall(tester, 3);
      expect(find.text('Film 2'), findsNothing);
      await tester.tap(find.byType(Tooltip).at(1));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Film 2'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 2));
    });
  });
}
