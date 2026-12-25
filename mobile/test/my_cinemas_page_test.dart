import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/cinema_order.dart';
import 'package:cnv/data/first_run.dart';
import 'package:cnv/data/models.dart';
import 'package:cnv/data/places.dart';
import 'package:cnv/data/position.dart';
import 'package:cnv/data/repository.dart';
import 'package:cnv/data/storage.dart';
import 'package:cnv/home.dart';
import 'package:cnv/main.dart';
import 'package:cnv/pages/my_cinemas_page.dart';
import 'package:cnv/theme.dart';
import 'package:cnv/widgets/cinema_map.dart';
import 'package:cnv/widgets/page_parts.dart';

import 'widget_test.dart' show FakeRepository;

/// The five cinemas, by name as in data.json.
CnvData five({bool places = true}) => CnvData.fromJson({
      'generated_at': '2026-12-24T00:20:00',
      'cinemas': [
        for (final (slug, name, lat, lon) in const [
          ('andromeda', 'Andromeda River (Zumpano)', 39.31499, 16.2634),
          ('citrigno', 'Cinema Citrigno (Cosenza)', 39.29647, 16.25384),
          ('garden', 'Cinema Garden (Rende)', 39.32502, 16.24158),
          ('italia', 'Cinema Teatro Italia A. Tieri (Cosenza)', 39.29078, 16.2524),
          ('unical', 'Cinema Unical (Rende)', 39.36774, 16.22543),
        ])
          {'slug': slug, 'name': name, 'url': '', if (places) 'lat': lat, if (places) 'lon': lon},
      ],
      'films': <Object>[],
      'shows': <Object>[],
    });

const quattromiglia = (lat: 39.345, lon: 16.241);

class FakePosition implements PositionSource {
  FakePosition(this.answer);

  Object answer; // a Place or a PositionProblem
  int asked = 0;
  Place? already; // the permission was given before
  Completer<void>? knownWait;
  int knownAsked = 0;
  Completer<void>? wait;
  final opened = <PositionProblem>[];

  @override
  Future<Place> find() async {
    asked++;
    await wait?.future;
    return switch (answer) { final Place p => p, final problem => throw problem };
  }

  @override
  Future<Place?> known() async {
    knownAsked++;
    await knownWait?.future;
    return already;
  }

  @override
  Future<bool> openSettings(PositionProblem problem) async {
    opened.add(problem);
    return true;
  }
}

/// An empty image for each tile, already there.
class BlankTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) => const _Blank();
}

class _Blank extends ImageProvider<_Blank> {
  const _Blank();

  @override
  Future<_Blank> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Blank key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: _image())));

  static ui.Image _image() {
    final recorder = ui.PictureRecorder();
    Canvas(recorder);
    return recorder.endRecording().toImageSync(1, 1);
  }
}

/// No network.
class NoTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) => _Broken();
}

class _Broken extends ImageProvider<_Broken> {
  @override
  Future<_Broken> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Broken key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(Future.error(Exception('offline')));
}

void main() {
  late FakePosition position;
  late MemoryStorage kept; // where the order chosen is kept

  setUp(() {
    position = FakePosition(quattromiglia);
    devicePosition = position;
    kept = MemoryStorage();
    cinemaOrder = CinemaOrder(storage: kept);
    CinemaMap.testTiles = BlankTiles.new;
  });
  tearDown(() {
    devicePosition = const DevicePosition();
    cinemaOrder = CinemaOrder();
    CinemaMap.testTiles = null;
  });

  Future<DataStore> storeOf(CnvData data) async {
    final store = DataStore(FakeRepository(LoadResult(data, offline: false)), clock: () => DateTime(2026, 12, 24, 10));
    await store.refresh();
    return store;
  }

  Future<DataStore> open(WidgetTester tester,
      {CnvData? data, bool first = false, Size size = const Size(390, 800), ValueChanged<bool>? onDone}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await storeOf(data ?? five());
    await tester.pumpWidget(MaterialApp(
      theme: cnvTheme(),
      home: MyCinemasPage(store: store, first: first, onDone: onDone ?? (_) {}),
    ));
    await tester.pumpAndSettle();
    return store;
  }

  List<String> names(WidgetTester tester) => [
        for (final tile in tester.widgetList<SwitchListTile>(find.byType(SwitchListTile))) (tile.title! as Text).data!,
      ];
  const byDistance = ['Cinema Garden', 'Cinema Unical', 'Andromeda River', 'Cinema Citrigno', 'Cinema Teatro Italia A. Tieri'];
  const file = 'ordine-cinema.txt';
  final question = find.byType(CnvDialog);
  const byName = ['Andromeda River', 'Cinema Citrigno', 'Cinema Garden', 'Cinema Teatro Italia A. Tieri', 'Cinema Unical'];
  final use = find.text('Usa la mia posizione');

  test('the kilometres in a straight line, written as in Italy', () {
    expect(kmBetween(quattromiglia, quattromiglia), 0);
    expect(kmBetween((lat: 39.29647, lon: 16.25384), (lat: 39.36774, lon: 16.22543)), closeTo(8.29, 0.05));
    expect([formatKm(0.4), formatKm(2.24), formatKm(9.96), formatKm(14.4)], ['meno di 1 km', '2,2 km', '10 km', '14 km']);
  });

  test('the place used is only approximate', () {
    expect(approximate((lat: 39.345678, lon: 16.241234)), (lat: 39.35, lon: 16.24));
  });

  group('the position', () {
    testWidgets('is not asked until the button is touched', (tester) async {
      await open(tester);
      expect(position.asked, 0);
      expect(names(tester), byName);
      expect(find.textContaining(' km'), findsNothing);
    });

    testWidgets('the first time it asks: kept by distance, the next time it is sorted by itself', (tester) async {
      await open(tester);
      await tester.tap(use);
      await tester.pumpAndSettle();
      expect(question, findsOneWidget);
      await tester.tap(find.text('Per distanza'));
      await tester.pumpAndSettle();
      expect(names(tester), byDistance);
      expect(kept.texts[file], 'distanza');

      await tester.pumpWidget(const SizedBox());
      position.already = quattromiglia;
      await open(tester);
      expect(names(tester), byDistance);
      expect([position.asked, question.evaluate().length], [1, 0]);
    });

    testWidgets('the first time it asks: by name, it stays so and does not ask again', (tester) async {
      await open(tester);
      await tester.tap(use);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alfabetico'));
      await tester.pumpAndSettle();
      expect(names(tester), byName);
      expect(kept.texts[file], 'nome');

      await tester.pumpWidget(const SizedBox());
      position.already = quattromiglia;
      await open(tester);
      expect(names(tester), byName);
      expect(position.knownAsked, 0); // not even read
      await tester.tap(use);
      await tester.pumpAndSettle();
      expect(question, findsNothing);
      expect(names(tester), byDistance); // it was touched: sorted for now
    });

    testWidgets('closed without an answer: sorted for now, and it asks again', (tester) async {
      await open(tester);
      await tester.tap(use);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(question, findsNothing);
      expect(names(tester), byDistance);
      expect(kept.texts, isEmpty);
    });

    testWidgets('the order can be changed later', (tester) async {
      kept.texts[file] = 'distanza';
      position.already = quattromiglia;
      await open(tester);
      await tester.tap(find.text('Usa l’ordine alfabetico'));
      await tester.pumpAndSettle();
      expect([names(tester), kept.texts[file]], [byName, 'nome']);
      expect(find.text('Rende · 2,2 km'), findsOneWidget); // the kilometres stay
      await tester.tap(find.text('Ordina per distanza'));
      await tester.pumpAndSettle();
      expect([names(tester), kept.texts[file]], [byDistance, 'distanza']);
    });

    testWidgets('kept by distance: sorted at once, without touching nor asking', (tester) async {
      kept.texts[file] = 'distanza';
      position.already = quattromiglia;
      await open(tester);
      expect(position.asked, 0);
      expect(names(tester),
          ['Cinema Garden', 'Cinema Unical', 'Andromeda River', 'Cinema Citrigno', 'Cinema Teatro Italia A. Tieri']);
      expect(find.text('Rende · 2,2 km'), findsOneWidget);
      expect(use, findsNothing);
    });

    testWidgets('kept but late: the rows do not move once a switch was touched', (tester) async {
      kept.texts[file] = 'distanza';
      position.already = quattromiglia;
      position.knownWait = Completer();
      await open(tester);
      await tester.tap(find.widgetWithText(SwitchListTile, 'Andromeda River'));
      position.knownWait!.complete();
      await tester.pumpAndSettle();
      expect(names(tester), byName);
      expect(use, findsOneWidget);
    });

    testWidgets('kept, arrived after the page was closed: nothing happens', (tester) async {
      kept.texts[file] = 'distanza';
      position.already = quattromiglia;
      position.knownWait = Completer();
      await open(tester);
      await tester.pumpWidget(const SizedBox());
      position.knownWait!.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('given: from the nearest, with the kilometres', (tester) async {
      await open(tester);
      await tester.tap(use);
      await tester.pumpAndSettle();
      expect(names(tester),
          ['Cinema Garden', 'Cinema Unical', 'Andromeda River', 'Cinema Citrigno', 'Cinema Teatro Italia A. Tieri']);
      expect(find.text('Rende · 2,2 km'), findsOneWidget);
      expect(find.textContaining('in linea d’aria'), findsOneWidget);
      expect(use, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('denied: the list stays by name, and it can be asked again', (tester) async {
      position.answer = PositionProblem.denied;
      await open(tester);
      await tester.tap(use);
      await tester.pumpAndSettle();
      expect(names(tester), byName);
      expect(find.textContaining('in ordine di nome'), findsOneWidget);
      expect(find.text('Apri le impostazioni'), findsNothing);

      position.answer = quattromiglia;
      await tester.tap(use);
      await tester.pumpAndSettle();
      expect(names(tester).first, 'Cinema Garden');
      expect(find.textContaining('in ordine di nome'), findsNothing);
    });

    for (final problem in [PositionProblem.off, PositionProblem.blocked]) {
      testWidgets('${problem.name}: it says so and opens the right settings', (tester) async {
        position.answer = problem;
        await open(tester);
        await tester.tap(use);
        await tester.pumpAndSettle();
        expect(names(tester), byName);
        expect(find.textContaining(problem == PositionProblem.off ? 'è spenta' : 'non ha il permesso'), findsOneWidget);
        await tester.tap(find.text('Apri le impostazioni'));
        expect(position.opened, [problem]);
      });
    }

    testWidgets('not arrived: the list stays', (tester) async {
      position.answer = PositionProblem.unavailable;
      await open(tester);
      await tester.tap(use);
      await tester.pumpAndSettle();
      expect(names(tester), byName);
      expect(find.textContaining('non arriva'), findsOneWidget);
    });

    testWidgets('from far away: it says which area CNV covers', (tester) async {
      position.answer = (lat: 45.46, lon: 9.19); // Milan
      await open(tester);
      await tester.tap(use);
      await tester.pumpAndSettle();
      expect(find.textContaining('CNV copre Cosenza e Rende'), findsOneWidget);
    });

    testWidgets('arrived after the page was closed: nothing happens', (tester) async {
      position.wait = Completer();
      await open(tester);
      await tester.tap(use);
      await tester.pump();
      expect(find.text('Cerco la posizione…'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      position.wait!.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('the map', () {
    testWidgets('does not move to where the user is: its images would tell it', (tester) async {
      await open(tester);
      Offset pin() => tester
          .getCenter(find.descendant(of: find.byType(CinemaMap), matching: find.bySemanticsLabel(RegExp('Andromeda'))));
      final before = pin();
      position.answer = (lat: 39.6, lon: 16.5);
      await tester.tap(use);
      await tester.pumpAndSettle();
      expect(tester.widget<CinemaMap>(find.byType(CinemaMap)).me, isNotNull);
      expect(pin(), before);
    });

    testWidgets('has the numbers of the list and names its authors', (tester) async {
      await open(tester);
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
      for (var n = 1; n <= 5; n++) {
        expect(find.descendant(of: find.byType(CinemaMap), matching: find.text('$n')), findsOneWidget);
        expect(find.descendant(of: find.byType(SwitchListTile), matching: find.text('$n')), findsOneWidget);
      }
    });

    testWidgets('a touch on a pin lights up its row, without turning it off', (tester) async {
      final store = await open(tester);
      Color? row(String name) =>
          tester.widget<Material>(find.ancestor(of: find.text(name), matching: find.byType(Material)).first).color;
      expect(row('Cinema Unical'), Colors.transparent);
      await tester.tapAt(tester.getCenter(find.descendant(of: find.byType(CinemaMap), matching: find.text('5'))));
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      expect(row('Cinema Unical'), isNot(Colors.transparent));
      expect(row('Cinema Garden'), Colors.transparent);
      expect(store.myCinemas.hidden, isEmpty);
    });

    testWidgets('two pins one over the other: the nearest to the touch', (tester) async {
      await open(tester);
      for (final (n, slug) in [('2', 'citrigno'), ('4', 'italia')]) {
        await tester.tapAt(tester.getCenter(find.descendant(of: find.byType(CinemaMap), matching: find.text(n))));
        await tester.pumpAndSettle(const Duration(milliseconds: 400));
        expect(tester.widget<CinemaMap>(find.byType(CinemaMap)).selected, slug);
      }
    });

    testWidgets('on a low screen the row of the pin is brought into sight', (tester) async {
      await open(tester, size: const Size(390, 560));
      await tester.tapAt(tester.getCenter(find.descendant(of: find.byType(CinemaMap), matching: find.text('5'))));
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      expect(find.text('Cinema Unical').hitTestable(), findsOneWidget);
    });

    testWidgets('without network it goes away and the list stays; Riprova brings it back', (tester) async {
      CinemaMap.testTiles = NoTiles.new;
      await open(tester);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.byType(CinemaMap), findsNothing);
      expect(find.textContaining('La mappa non si carica'), findsOneWidget);
      expect(names(tester), byName);
      expect(tester.takeException(), isNull);

      CinemaMap.testTiles = BlankTiles.new;
      await tester.tap(find.text('Riprova'));
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
      expect(find.byType(CinemaMap), findsOneWidget);
    });

    testWidgets('an old copy of the data, without places: only the switches', (tester) async {
      await open(tester, data: five(places: false));
      expect(find.byType(CinemaMap), findsNothing);
      expect(use, findsNothing);
      expect(names(tester), byName);
    });

    testWidgets('on a PC it is beside the list', (tester) async {
      await open(tester, size: const Size(1280, 800));
      expect(tester.getTopLeft(find.byType(CinemaMap)).dx, greaterThan(tester.getTopRight(find.byType(SwitchListTile).first).dx));
      expect(find.text('Salva').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('a choice arrived from the account while the page is open is followed, but for the switches touched', (tester) async {
    var done = 0;
    final store = await open(tester, onDone: (_) => done++);
    bool on(String name) => tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, name)).value;
    await store.myCinemas.choose({'unical'});
    await tester.pumpAndSettle();
    expect(on('Cinema Unical'), isFalse);
    await tester.tap(find.text('Salva')); // nothing touched: the choice stays as it is
    await tester.pumpAndSettle();
    expect([store.myCinemas.hidden, done], [{'unical'}, 1]);
    await tester.tap(find.widgetWithText(SwitchListTile, 'Cinema Garden'));
    await store.myCinemas.choose({});
    await tester.pumpAndSettle();
    expect([on('Cinema Unical'), on('Cinema Garden')], [true, false]);
    // Turned off from another phone after the touch: saving here does not turn it on again
    await store.myCinemas.choose({'citrigno'});
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();
    expect(store.myCinemas.hidden, {'citrigno', 'garden'});
  });

  group('the first page', () {
    Future<(DataStore, MemoryStorage)> start(WidgetTester tester, {bool used = false}) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final storage = MemoryStorage();
      if (used) storage.texts['data.json'] = '{}';
      final first = FirstRun(storage: storage, oldVotes: () async => null, updated: () async => false);
      await first.load();
      final store = await storeOf(five());
      await tester.pumpWidget(CnvApp(store: store, firstRun: first));
      await tester.pumpAndSettle();
      return (store, storage);
    }

    testWidgets('a new install chooses its cinemas, then goes to In sala', (tester) async {
      final (store, storage) = await start(tester);
      expect(find.text('QUALI CINEMA SEGUI?'), findsOneWidget);
      expect(find.byType(HomeShell), findsNothing);
      expect(find.byType(CinemaMap), findsNothing); // only with the position
      await tester.tap(find.widgetWithText(SwitchListTile, 'Cinema Unical'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continua'));
      await tester.pumpAndSettle();
      expect(store.myCinemas.hidden, {'unical'});
      expect(find.byType(HomeShell), findsOneWidget);
      expect(find.text('QUALI CINEMA SEGUI?'), findsNothing);
      final again = FirstRun(storage: storage, oldVotes: () async => null, updated: () async => false);
      await again.load();
      expect(again.asking, isFalse);
    });

    testWidgets('a choice that cannot be saved: the app opens, and asks again at the next start', (tester) async {
      final storage = MemoryStorage();
      final first = FirstRun(storage: storage, oldVotes: () async => null, updated: () async => false);
      await first.load();
      await first.finish(saved: false);
      expect(first.asking, isFalse);
      await first.load();
      expect(first.asking, isTrue);
    });

    testWidgets('with the position the map appears', (tester) async {
      await start(tester);
      await tester.tap(use);
      await tester.pumpAndSettle();
      expect(find.byType(CinemaMap), findsOneWidget);
      expect(names(tester).first, 'Cinema Garden');
    });

    testWidgets('who updates the app does not see it', (tester) async {
      await start(tester, used: true);
      expect(find.byType(HomeShell), findsOneWidget);
      expect(find.text('QUALI CINEMA SEGUI?'), findsNothing);
    });
  });
}
