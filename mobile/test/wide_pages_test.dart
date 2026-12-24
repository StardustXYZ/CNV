import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/account.dart';
import 'package:cnv/data/repository.dart';
import 'package:cnv/main.dart';
import 'package:cnv/pages/account_page.dart';
import 'package:cnv/pages/cinema_page.dart';
import 'package:cnv/pages/in_sala_page.dart';
import 'package:cnv/pages/privacy_page.dart';

import 'account_test.dart' show FakeBackend;
import 'programme_test.dart' show sample;
import 'widget_test.dart' show storeWith;

/// Opens a page on a screen this wide.
Future<void> _open(WidgetTester tester, double width, Widget Function(DataStore) page) async {
  tester.view.physicalSize = Size(width, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final store = await storeWith(LoadResult(sample(), offline: false));
  await tester.pumpWidget(CnvApp(store: store));
  await tester.pumpAndSettle();
  Navigator.of(tester.element(find.byType(InSalaPage))).push(MaterialPageRoute<void>(builder: (_) => page(store)));
  await tester.pumpAndSettle();
}

final _google = find.ancestor(of: find.text('Accedi con Google'), matching: find.byWidgetPredicate((w) => w is FilledButton));

void main() {
  testWidgets('Privacy on a PC: a column in the middle', (tester) async {
    await _open(tester, 1400, (_) => const PrivacyPage());
    final text = tester.getRect(find.textContaining('La posizione è facoltativa'));
    expect(text.left, 340);
    expect(text.width, lessThanOrEqualTo(720));
  });

  testWidgets('Accedi on a PC: a narrow column in the middle', (tester) async {
    await _open(tester, 1400, (_) => EmailLoginPage(account: AccountStore(FakeBackend())));
    final button = tester.getRect(_google);
    expect(button.width, 440);
    expect(button.center.dx, 700);
  });

  testWidgets('on a phone they keep their margins', (tester) async {
    await _open(tester, 400, (_) => EmailLoginPage(account: AccountStore(FakeBackend())));
    expect(tester.getRect(_google).width, 360);
  });

  testWidgets('a cinema on a PC: its sign on the left, the shows on the right', (tester) async {
    late String slug;
    await _open(tester, 1400, (store) => CinemaPage(slug: slug = store.data!.shows.first.cinema, store: store));
    final page = find.byType(CinemaPage);
    expect(slug, isNotEmpty);
    final site = tester.getRect(find.descendant(of: page, matching: find.text('Sito del cinema')));
    final hint = tester.getRect(find.descendant(of: page, matching: find.textContaining('Tocca un orario')));
    expect(site.right, lessThan(hint.left));
  });
}
