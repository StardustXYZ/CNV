import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/models.dart';

/// test/fixtures/contract.json is written by the backend (tests/test_data_contract.py,
/// from build_data()): what the app reads every night.
Map<String, dynamic> contract() =>
    jsonDecode(File('test/fixtures/contract.json').readAsStringSync()) as Map<String, dynamic>;

void main() {
  test('the app reads every record the backend writes', () {
    final raw = contract();
    final data = CnvData.fromJson(raw);

    expect(data.skippedRecords, 0);
    expect(data.schemaVersion, supportedSchemaVersion);
    expect(data.newerThanApp, isFalse);
    expect(data.cinemas, hasLength((raw['cinemas'] as List).length));
    expect(data.films, hasLength((raw['films'] as List).length));
    expect(data.shows, hasLength((raw['shows'] as List).length));
    expect(data.announcements, hasLength((raw['coming'] as List).length));
    expect(data.sitePages.values.expand((p) => p.keys), hasLength((raw['pages'] as List).length));
    expect(data.merged, {50: 1});
    expect(data.notUpdated, {'andromeda': '2026-10-29', 'garden': null});
  });

  test('every field of the backend arrives in the app', () {
    final data = CnvData.fromJson(contract());
    final clay = data.filmsById[1]!;
    expect(
      [clay.title, clay.rawTitle, clay.status, clay.tmdbId, clay.poster, clay.year, clay.genre, clay.runtime],
      ['Clayface', 'CLAYFACE V.O.', 'in_sala', 1, 'https://img/clay.jpg', 2026, 'Horror', 115],
    );
    expect([clay.plot, clay.director, clay.cast, clay.lastSeen, clay.since], ['Trama', 'Ada Rossi', 'Uno, Due', '2026-10-30', '2026-10-30']);
    expect(data.filmsById[2]!.event, isTrue);
    expect(data.filmsById[4]!.left, '2026-10-08');

    final vo = data.shows.firstWhere((s) => s.originalLanguage);
    expect([vo.filmId, vo.cinema, vo.day, vo.time, vo.sala, vo.url, vo.age],
        [1, 'andromeda', '2026-10-30', '21:00', 'Sala 1', 'https://andromeda.example/buy/1', 14]);
    expect(data.announcements.map((a) => a.date), containsAll(['2026-12-17', null]));
    expect(data.sitePages[3], {'andromeda': 'https://andromeda.example/dune'});
    expect(data.cinemasBySlug['garden']!.city, 'Rende');
  });

  test('the place of a cinema and the map arrive, and are not needed', () {
    final raw = contract();
    var data = CnvData.fromJson(raw);
    expect(data.cinemasBySlug['andromeda']!.place, (lat: 39.31499, lon: 16.2634));
    expect(data.cinemasBySlug['garden']!.place, isNull);
    expect([data.map.tiles, data.map.credit], ['https://mappa.example/{z}/{x}/{y}.png', '© Mappa di prova']);
    expect(data.following({'garden'}).map.credit, '© Mappa di prova');

    raw.remove('map');
    for (final c in raw['cinemas'] as List) {
      (c as Map)..remove('lat')..remove('lon');
    }
    data = CnvData.fromJson(raw); // the file of before
    expect(data.cinemas.map((c) => c.place), everyElement(isNull));
    expect(data.map.credit, contains('OpenStreetMap'));
  });

  test('a place or a map written badly is left out, the cinema stays', () {
    for (final (lat, lon) in [('39', 16), (39, null), (390, 16), (39, 200)]) {
      final raw = contract();
      (raw['cinemas'] as List).first..['lat'] = lat..['lon'] = lon;
      final data = CnvData.fromJson(raw);
      expect([data.skippedRecords, data.cinemas.length, data.cinemas.first.place], [0, 2, null]);
    }
    const credit = '© X';
    for (final map in [
      null,
      'x',
      {'tiles': 'http://a.example/{z}/{x}/{y}.png', 'credit': credit},
      {'tiles': 'https://a.example/{z}/{x}.png', 'credit': credit},
      {'tiles': 'https://a.example/{z}/{x}/{y}.png', 'credit': ' '},
    ]) {
      expect(identical(CnvData.fromJson(contract()..['map'] = map).map, MapSource.openStreetMap), isTrue, reason: '$map');
    }
  });

  test('a broken record is left out, the rest of the file stays', () {
    final raw = contract();
    (raw['films'] as List).add({'id': 'nove', 'title': 'Senza numero', 'status': 'in_sala'});
    (raw['films'] as List).add({'id': 9, 'status': 'in_sala'}); // no title
    (raw['shows'] as List).add({'f': 1, 'c': 'garden', 'd': '30/10/2026', 't': '21:00'}); // day in another form
    (raw['shows'] as List).add({'f': 1, 'c': 'garden', 'd': '2026-10-30', 't': '21'}); // time without minutes
    (raw['shows'] as List).add('non è una riga');
    (raw['coming'] as List).add({'f': 3}); // no cinema
    (raw['pages'] as List).add({'f': 1, 'c': 'garden'}); // no address
    (raw['merged'] as Map<String, dynamic>)['sessanta'] = 1;

    final data = CnvData.fromJson(raw);
    expect(data.skippedRecords, 8);
    expect(data.films, hasLength(4));
    expect(data.shows, hasLength(3));
    expect(data.announcements, hasLength(2));
    expect(data.merged, {50: 1});
  });

  test('a field written badly is left empty, the film stays', () {
    final raw = contract();
    final film = (raw['films'] as List).first as Map<String, dynamic>;
    film['runtime'] = '115 minuti';
    film['year'] = null;
    film['left'] = 'ieri';
    film['event'] = 'sì';
    (raw['coming'] as List).first['d'] = 'dicembre';
    raw['not_updated'] = {'garden': 'ieri'};
    raw['settings'] = {'days_to_uscito': 'sette'};

    final data = CnvData.fromJson(raw);
    expect(data.skippedRecords, 0);
    final clay = data.filmsById[1]!;
    expect([clay.title, clay.runtime, clay.year, clay.left, clay.event], ['Clayface', null, null, null, false]);
    expect(data.announcements.first.date, isNull);
    expect(data.notUpdated, {'garden': null});
    expect(data.settings.daysToUscito, 7);
  });

  test('days and times that do not exist are not turned into other ones', () {
    final raw = contract();
    (raw['shows'] as List).add({'f': 1, 'c': 'garden', 'd': '2026-02-31', 't': '21:00'}); // would be 3 March
    (raw['shows'] as List).add({'f': 1, 'c': 'garden', 'd': '2026-10-30', 't': '25:90'});
    final film = (raw['films'] as List).first as Map<String, dynamic>;
    film['since'] = '2026-13-01';

    final data = CnvData.fromJson(raw);
    expect(data.skippedRecords, 2);
    expect(data.shows, hasLength(3));
    expect(data.filmsById[1]!.since, isNull);
  });

  for (final key in ['films', 'shows', 'cinemas', 'coming', 'pages', 'merged', 'not_updated', 'settings']) {
    test('"$key" of the wrong kind refuses the whole file: the saved copy is kept', () {
      final raw = contract()..[key] = 'rotto';
      expect(() => CnvData.fromJson(raw), throwsFormatException);
    });
    test('"$key" written as null refuses the whole file', () {
      final raw = contract()..[key] = null;
      expect(() => CnvData.fromJson(raw), throwsFormatException);
    });
  }

  test('a file from a newer backend is still read, and says so', () {
    final raw = contract()..['schema_version'] = supportedSchemaVersion + 1;
    final data = CnvData.fromJson(raw);
    expect(data.newerThanApp, isTrue);
    expect(data.films, hasLength(4));
  });

  test('an older file without schema_version counts as version 1', () {
    final raw = contract()..remove('schema_version');
    expect(CnvData.fromJson(raw).schemaVersion, 1);
  });

  test('a file without generated_at is refused: the saved copy is kept', () {
    final raw = contract()..remove('generated_at');
    expect(() => CnvData.fromJson(raw), throwsA(anything));
  });
}
