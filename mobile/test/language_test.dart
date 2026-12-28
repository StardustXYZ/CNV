import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/format.dart';
import 'package:cnv/data/places.dart';
import 'package:cnv/data/release_notifications.dart';
import 'package:cnv/data/repository.dart';
import 'package:cnv/data/models.dart';
import 'package:cnv/data/storage.dart';
import 'package:cnv/data/personal.dart';
import 'package:cnv/l10n/dates.dart';
import 'package:cnv/l10n/tr.dart';
import 'package:cnv/main.dart';

import 'widget_test.dart' show storeWith;

Map<String, dynamic> _texts(String language) => jsonDecode(File('lib/l10n/app_$language.arb').readAsStringSync());

/// {name} and {name, plural...}, without the words inside.
Set<String> _placeholders(String text) => {for (final m in RegExp(r'\{(\w+)(?=[,}])').allMatches(text)) m[1]!};

void main() {
  tearDown(() => useLanguage([const Locale('it')]));

  final languages = [
    for (final f in Directory('lib/l10n').listSync())
      if (RegExp(r'app_(\w+)\.arb$').firstMatch(f.path) case final m?) m[1]!,
  ];

  test('every language has all the texts, with the same placeholders', () {
    final italian = _texts('it')..removeWhere((k, _) => k.startsWith('@'));
    for (final language in languages) {
      final texts = _texts(language)..removeWhere((k, _) => k.startsWith('@'));
      expect(texts.keys.toSet(), italian.keys.toSet(), reason: language);
      for (final k in italian.keys) {
        final names = (_texts('it')['@$k']?['placeholders'] as Map?)?.keys.toSet() ?? {};
        expect(_placeholders(texts[k]).intersection(names.cast<String>()), names, reason: '$language, $k');
      }
      useLanguage([Locale(language)]);
      expect(dateWords.weekdays, hasLength(7));
      expect(dateWords.months, hasLength(12));
    }
  });

  test('the first language of the phone that CNV has, otherwise English', () {
    expect(languageFor(const [Locale('it', 'IT')]).languageCode, 'it');
    expect(languageFor(const [Locale('en', 'US'), Locale('it')]).languageCode, 'en');
    expect(languageFor(const [Locale('fr'), Locale('it')]).languageCode, 'it');
    expect(languageFor(const [Locale('de')]).languageCode, 'en');
    expect(languageFor(const []).languageCode, 'en');
  });

  test('days, kilometres, genres and notifications in English', () {
    useLanguage([const Locale('en')]);
    expect(formatDay('2026-11-16', '2026-11-16'), 'today');
    expect(formatDay('2026-11-17', '2026-11-16'), 'tomorrow');
    expect(formatDay('2026-11-23', '2026-11-16'), 'Mon 23/11');
    expect(longDate('2027-01-05', '2026-11-16'), '5 January 2027');
    expect(formatKm(2.2), '2.2 km');
    expect(genreName('Commedia'), 'Comedy');
    expect(genreName('Genere mai visto'), 'Genere mai visto');
    const film = Film(id: 1, title: 'Hope', status: 'in_uscita');
    expect(ReleaseNotice('2026-11-20', [film]).title, '🎬 Out today: Hope');
    expect(tr.filmsInCinemas(1, 1), '1 film in 1 cinema');
    expect(tr.filmsInCinemas(3, 2), '3 films in 2 cinemas');
  });

  testWidgets('with the app open, the language of the phone changes the words', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('it', 'IT')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final data = CnvData.fromJson({'generated_at': '2026-11-14T03:00+01:00', 'cinemas': [], 'films': [], 'shows': [], 'coming': []});
    await tester.pumpWidget(CnvApp(
      personal: PersonalStore(storage: MemoryStorage()),
      store: await storeWith(LoadResult(data, offline: false)),
      followLanguage: true,
    ));
    await tester.pumpAndSettle();
    expect(find.text('In uscita'), findsWidgets);
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'GB')];
    await tester.pumpAndSettle();
    expect(find.text('Coming soon'), findsWidgets);
    expect(find.text('In uscita'), findsNothing);
    expect(find.text('Chi ni vidimu?'), findsWidgets); // the motto stays
  });
}
