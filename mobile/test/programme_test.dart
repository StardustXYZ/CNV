import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:cnv/data/models.dart';
import 'package:cnv/data/programme.dart';

/// Saturday 14/11/2026: Clayface today and tomorrow, Hope only tomorrow, Dune announced,
/// Avengers in presale in December.
CnvData sample() => CnvData.fromJson({
      'generated_at': '2026-11-14T03:00+01:00',
      'settings': {'days_to_uscito': 7, 'days_to_uscito_evento': 3, 'show_extra_minutes': 10},
      'cinemas': [
        {'slug': 'andromeda', 'name': 'Andromeda River', 'url': 'https://andromeda.example'},
        {'slug': 'garden', 'name': 'Cinema Garden', 'url': 'https://garden.example'},
      ],
      'films': [
        {'id': 1, 'title': 'Clayface', 'status': 'in_sala', 'runtime': 100, 'genre': 'Horror', 'since': '2026-11-05'},
        {
          'id': 2, 'title': 'Hope', 'status': 'in_sala', 'genre': 'Fantascienza', 'since': '2026-11-13',
          'director': 'Ada Rossi', 'cast': 'Uno Primo, Due Secondo',
          'plot': 'In un villaggio sperduto ${'qualcosa di strano accade ogni notte, ' * 12}e nessuno sa perché.',
        },
        {'id': 3, 'title': 'Dune', 'status': 'in_uscita'},
        {'id': 4, 'title': 'Avengers', 'status': 'in_uscita'},
        {'id': 5, 'title': 'Frankie', 'status': 'in_sala', 'last_seen': '2026-11-10'}, // no shows left
      ],
      'shows': [
        {'f': 1, 'c': 'andromeda', 'd': '2026-11-14', 't': '18:00', 's': 'Sala 1', 'u': ''}, // started
        {'f': 1, 'c': 'andromeda', 'd': '2026-11-14', 't': '21:00', 's': 'Sala 1', 'u': 'https://buy/1', 'age': 14},
        {'f': 1, 'c': 'garden', 'd': '2026-11-14', 't': '20:30', 's': 'Sala A', 'u': 'https://buy/2'},
        {'f': 1, 'c': 'garden', 'd': '2026-11-14', 't': '20:30', 's': 'Sala A', 'u': 'https://buy/2'}, // repeated
        {'f': 1, 'c': 'andromeda', 'd': '2026-11-15', 't': '17:00', 's': 'Sala 2', 'u': ''},
        {'f': 2, 'c': 'garden', 'd': '2026-11-15', 't': '21:15', 's': 'Sala B', 'u': '', 'vo': true},
        {'f': 4, 'c': 'andromeda', 'd': '2026-12-16', 't': '20:30', 's': 'Sala 3', 'u': ''},
        {'f': 5, 'c': 'andromeda', 'd': '2026-11-10', 't': '21:00', 's': 'Sala 1', 'u': ''}, // past
      ],
      'coming': [
        {'f': 3, 'c': 'garden', 'd': null},
        {'f': 4, 'c': 'garden', 'd': '2026-12-18'},
      ],
      'pages': [
        {'f': 4, 'c': 'andromeda', 'u': 'https://andromeda.example/avengers'},
        {'f': 4, 'c': 'garden', 'u': 'https://garden.example/avengers'},
      ],
      'merged': {'42': 1},
      'not_updated': {'garden': '2026-11-13'},
    });

void main() {
  final now = DateTime(2026, 11, 14, 20, 0);

  test('allo scoccare della mezzanotte cambia solo il film che esce oggi', () {
    final data = sample();
    final avengers = data.filmsById[4]!;
    final prima = Programme.build(data, DateTime(2026, 12, 15, 23, 59));
    expect(prima.inUscita, contains(avengers));
    expect(prima.inSala, isNot(contains(avengers)));

    final dopo = Programme.build(data, DateTime(2026, 12, 16));
    expect(dopo.inSala, contains(avengers));
    expect(dopo.inUscita, isNot(contains(avengers)));
    expect(dopo.days, contains('2026-12-16'));
    expect(dopo.inUscita.single.title, 'Dune');
    expect(dopo.isInSala(data.filmsById[5]!), isTrue);
    expect(avengers.inUscita, isTrue); // Il dato ricevuto resta intatto.
  });

  test('conta anche il primo spettacolo passato o escluso dai filtri', () {
    final data = sample();
    data.shows.add(const Show(filmId: 4, cinema: 'garden', day: '2026-11-14', time: '17:00'));
    final p = Programme.build(data, DateTime(2026, 11, 15, 12), cinema: 'andromeda');
    expect(p.inSala.map((f) => f.title), contains('Avengers'));
    expect(p.inUscita, isEmpty);
    expect(p.isInSala(data.filmsById[2]!), isTrue);
  });

  test('the file is read with its extra lists', () {
    final data = sample();
    expect(data.filmsById[1]!.title, 'Clayface');
    expect(data.merged, {42: 1});
    expect(data.notUpdated, {'garden': '2026-11-13'});
    expect(data.sitePages[4], {'andromeda': 'https://andromeda.example/avengers', 'garden': 'https://garden.example/avengers'});
    expect(data.sitePages[1], isNull);
    expect(CnvData.fromJson({'generated_at': '2026-11-14T03:00+01:00'}).sitePages, isEmpty); // an older file
    expect(data.generatedAt.toUtc(), DateTime.utc(2026, 11, 14, 2, 0));
  });

  test('next shows: the rest of today, else the next day with shows', () {
    final data = sample();
    final p = Programme.build(data, now);
    final clay = p.nextShows(data.filmsById[1]!)!;
    expect(clay.day, '2026-11-14');
    expect(clay.byCinema.keys.toSet(), {'andromeda', 'garden'});
    final andromeda = sortedSalas(clay.byCinema['andromeda']!);
    expect(andromeda.single.value.map((s) => s.start), [DateTime(2026, 11, 14, 21, 0)]); // 18:00 already started
    expect(andromeda.single.value.single.end, DateTime(2026, 11, 14, 22, 50)); // 100 min + 10
    expect(sortedSalas(clay.byCinema['garden']!).single.value, hasLength(1)); // the repeated 20:30 once

    expect(p.nextShows(data.filmsById[2]!)!.day, '2026-11-15'); // Hope: tomorrow
    expect(p.nextShows(data.filmsById[5]!), isNull); // Frankie: nothing left
  });

  test('the part of the day of a show: after midnight is still the evening', () {
    expect(DayPart.of(DateTime(2026, 11, 14, 10, 30)), DayPart.beforeSix);
    expect(DayPart.of(DateTime(2026, 11, 14, 17, 59)), DayPart.beforeSix);
    expect(DayPart.of(DateTime(2026, 11, 14, 18, 0)), DayPart.sixToNine);
    expect(DayPart.of(DateTime(2026, 11, 14, 21, 0)), DayPart.afterNine);
    expect(DayPart.of(DateTime(2026, 11, 15, 0, 30)), DayPart.afterNine);
  });

  test('shows kept by "Quando" and "Solo V.O.", with their V.O. and age', () {
    final data = sample();
    final late = Programme.build(data, now, filter: const ShowFilter(dayPart: DayPart.afterNine));
    final clay = late.nextShows(data.filmsById[1]!)!;
    expect(clay.byCinema.keys, ['andromeda']); // the Garden's 20:30 is not after nine
    expect(clay.byCinema['andromeda']!.values.single.single.age, 14);
    expect(late.nextShows(data.filmsById[2]!)!.byCinema['garden']!.values.single.single.originalLanguage, isTrue);

    final vo = Programme.build(data, now, filter: const ShowFilter(originalLanguage: true));
    expect(vo.inSala.map((f) => f.title), ['Hope']);
    expect(const ShowFilter().any, isFalse);
  });

  test('counts and cinemas of In sala and In uscita', () {
    final data = sample();
    final p = Programme.build(data, now);
    expect(p.inSala.map((f) => f.title), ['Clayface', 'Hope']);
    expect(p.inUscita.map((f) => f.title), ['Dune', 'Avengers']);
    final avengers = p.cinemaReleases(data.filmsById[4]!);
    expect([for (final r in avengers) (r.cinema, r.date, r.announced)], [
      ('andromeda', '2026-12-16', false),
      ('garden', '2026-12-18', true),
    ]);
    expect(p.cinemaReleases(data.filmsById[3]!).single.date, isNull); // announced without a date
  });

  test('only one cinema', () {
    final data = sample();
    final p = Programme.build(data, now, cinema: 'garden');
    expect(p.inSala.map((f) => f.title), ['Clayface', 'Hope']);
    expect(p.nextShows(data.filmsById[1]!)!.byCinema.keys, ['garden']);
    expect(p.inUscita.map((f) => f.title), ['Dune', 'Avengers']); // announced at the Garden
  });

  test("today's real data.json is read without errors", () {
    final text = File('test/fixtures/data.json').readAsStringSync();
    final data = CnvData.fromJson(jsonDecode(text) as Map<String, dynamic>);
    expect(data.films, isNotEmpty);
    expect(data.cinemas.length, 5);
    for (final s in data.shows) {
      expect(data.cinemasBySlug.containsKey(s.cinema), isTrue);
    }
    // Every show's film is in the list, and the rules run on all of them
    final p = Programme.build(data, data.generatedAt.toLocal());
    expect(p.inSala, isNotEmpty);
  });
}
