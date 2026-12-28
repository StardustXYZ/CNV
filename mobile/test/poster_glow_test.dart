import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/models.dart';
import 'package:cnv/data/repository.dart';
import 'package:cnv/main.dart';
import 'package:cnv/pages/film_page.dart';
import 'package:cnv/pages/in_sala_page.dart';
import 'package:cnv/theme.dart';
import 'package:cnv/widgets/poster_glow.dart';

import 'cinema_motion_test.dart' show still;
import 'widget_test.dart' show phoneView, storeWith;

double contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

Future<void> _open(WidgetTester tester, {String? poster}) async {
  phoneView(tester);
  final data = CnvData.fromJson({
    'generated_at': '2026-11-14T03:00+01:00',
    'cinemas': [
      {'slug': 'a', 'name': 'Cinema Garden (Rende)', 'url': ''},
    ],
    'films': [
      {'id': 1, 'title': 'Dune', 'status': 'in_sala', 'since': '2026-11-10', 'poster': ?poster, 'plot': 'La trama. ' * 200},
    ],
    'shows': const [],
    'coming': const [],
    'settings': const {},
  });
  final store = await storeWith(LoadResult(data, offline: false));
  await tester.pumpWidget(still(CnvApp(store: store)));
  await tester.pump();
  Navigator.of(tester.element(find.byType(InSalaPage)))
      .push(MaterialPageRoute<void>(builder: (_) => FilmPage(film: data.filmsById[1]!, store: store)));
  await tester.pumpAndSettle();
}

void main() {
  test('on a poster of any color the text of every theme can still be read', () {
    const steps = [0, 64, 128, 192, 255];
    for (final p in [...cnvPalettes, ...cnvLightPalettes]) {
      final light = p.brightness == Brightness.light;
      final m = PosterGlow.lively(light: light);
      for (final r in steps) {
        for (final g in steps) {
          for (final b in steps) {
            int seen(int row) => (m[row] * r + m[row + 1] * g + m[row + 2] * b + m[row + 4]).round().clamp(0, 255);
            final glow = Color.fromARGB(255, seen(0), seen(5), seen(10));
            final behind = Color.alphaBlend(glow.withValues(alpha: PosterGlow.strength(light: light)), p.background);
            expect(contrast(p.text, behind), greaterThanOrEqualTo(4.5), reason: '${p.id} $light $r $g $b');
          }
        }
      }
    }
  });

  test('in the light themes every text can be read', () {
    expect([for (final p in cnvLightPalettes) p.id], [for (final p in cnvPalettes) p.id]);
    for (final p in cnvLightPalettes) {
      for (final back in [p.background, p.surface, p.surface2]) {
        for (final text in [p.text, p.textMuted, p.accent, p.green, p.yellow, p.red]) {
          expect(contrast(text, back), greaterThanOrEqualTo(4.5), reason: '${p.id} $text $back');
        }
      }
      expect(contrast(p.onAccent, p.accent), greaterThanOrEqualTo(4.5), reason: p.id);
      // The days on the strip: white on the deep colour
      expect(contrast(Colors.white, p.velvet), greaterThanOrEqualTo(4.5), reason: p.id);
    }
  });

  testWidgets('the colors of the poster go up with the page', (tester) async {
    await _open(tester, poster: 'https://image.example/p.jpg');
    double top() => tester.getTopLeft(find.descendant(of: find.byType(PosterGlow), matching: find.byType(ClipRect))).dy;
    expect(top(), 0);
    await tester.tap(find.text('Altro'));
    await tester.pumpAndSettle();
    await tester.drag(find.descendant(of: find.byType(FilmPage), matching: find.byType(ListView)).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(top(), lessThan(-100));
  });

  testWidgets('a film without a poster has no colors behind', (tester) async {
    await _open(tester);
    expect(find.byType(PosterGlow), findsNothing);
    expect(find.descendant(of: find.byType(FilmPage), matching: find.text('DUNE')), findsOneWidget);
  });
}
