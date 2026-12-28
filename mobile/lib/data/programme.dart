/// The shows not started yet, grouped as the pages need them (buildContext in phone/app.js).
library;

import 'models.dart';
import 'schedule.dart';
import '../l10n/tr.dart';

class UpcomingShow {
  const UpcomingShow({required this.start, required this.url, this.end, this.originalLanguage = false, this.age});

  final DateTime start;
  final DateTime? end; // estimated from the runtime
  final String url;
  final bool originalLanguage;
  final int? age;
}

/// The part of the day a show starts in, for the "Quando" filter. Shows after midnight
/// belong to the evening before, so they are late ones.
enum DayPart {
  beforeSix,
  sixToNine,
  afterNine;

  String get label => switch (this) {
        beforeSix => tr.partBeforeSix,
        sixToNine => tr.partSixToNine,
        afterNine => tr.partAfterNine,
      };

  static DayPart of(DateTime start) =>
      start.hour < 6 || start.hour >= 21 ? afterNine : (start.hour >= 18 ? sixToNine : beforeSix);
}

/// Which shows count: the "Quando" and "Solo V.O." filters (none: all of them).
class ShowFilter {
  const ShowFilter({this.dayPart, this.originalLanguage = false});

  final DayPart? dayPart;
  final bool originalLanguage;

  bool get any => dayPart != null || originalLanguage;

  bool keeps(Show show, DateTime start) =>
      (dayPart == null || DayPart.of(start) == dayPart) && (!originalLanguage || show.originalLanguage);
}

/// The next shows of a film: the rest of today, or the next day with shows when today is over.
class NextShows {
  const NextShows(this.day, this.byCinema);

  final String day;
  final Map<String, Map<String, List<UpcomingShow>>> byCinema; // cinema slug -> sala -> shows
}

/// A cinema that has (or announces) a film, with its first date.
class CinemaRelease {
  const CinemaRelease(this.cinema, this.date, {this.announced = false});

  final String cinema;
  final String? date; // null: announced without a date
  final bool announced; // only in a coming-soon list, no shows yet
}

class Programme {
  Programme._(this.data, this.now, this.day, this._upcoming, this._firstByCinema, this.byCinemaDay, this._announced);

  final CnvData data;
  final DateTime now;
  final String day; // programme day in progress
  late final String today = isoDate(now); // Le uscite cambiano alle 00:00, anche se la serata continua.
  final Map<int, Map<String, Map<String, Map<String, List<UpcomingShow>>>>> _upcoming; // film -> day -> cinema -> sala
  final Map<int, Map<String, String>> _firstByCinema; // film -> cinema -> first upcoming day
  final Map<String, Map<String, Map<int, Map<String, List<UpcomingShow>>>>> byCinemaDay; // cinema -> day -> film -> sala
  final Map<int, Map<String, List<String>>> _announced; // film -> cinema -> announced dates

  /// Only the shows still to come at [now]; with [cinema], only that cinema's, and with
  /// [filter] only the ones it keeps.
  factory Programme.build(CnvData data, DateTime now, {String? cinema, ShowFilter filter = const ShowFilter()}) {
    final day = programmeDay(now);
    final upcoming = <int, Map<String, Map<String, Map<String, List<UpcomingShow>>>>>{};
    final firstByCinema = <int, Map<String, String>>{};
    final byCinemaDay = <String, Map<String, Map<int, Map<String, List<UpcomingShow>>>>>{};
    for (final s in data.shows) {
      if (s.day.compareTo(day) < 0 || (cinema != null && s.cinema != cinema)) continue;
      final start = showStart(s.day, s.time);
      if (s.day == day && start.isBefore(now)) continue; // already started
      if (!filter.keeps(s, start)) continue;
      final show = UpcomingShow(
        start: start,
        end: showEnd(start, data.filmsById[s.filmId], data.settings),
        url: s.url.isNotEmpty ? s.url : (data.cinemasBySlug[s.cinema]?.url ?? ''),
        originalLanguage: s.originalLanguage,
        age: s.age,
      );
      upcoming.putIfAbsent(s.filmId, () => {}).putIfAbsent(s.day, () => {}).putIfAbsent(s.cinema, () => {})
          .putIfAbsent(s.sala, () => []).add(show);
      byCinemaDay.putIfAbsent(s.cinema, () => {}).putIfAbsent(s.day, () => {}).putIfAbsent(s.filmId, () => {})
          .putIfAbsent(s.sala, () => []).add(show);
      final firsts = firstByCinema.putIfAbsent(s.filmId, () => {});
      final known = firsts[s.cinema];
      if (known == null || s.day.compareTo(known) < 0) firsts[s.cinema] = s.day;
    }
    final announced = <int, Map<String, List<String>>>{};
    for (final a in data.announcements) {
      if (cinema != null && a.cinema != cinema) continue;
      final dates = announced.putIfAbsent(a.filmId, () => {}).putIfAbsent(a.cinema, () => []);
      if (a.date != null) dates.add(a.date!);
    }
    return Programme._(data, now, day, upcoming, firstByCinema, byCinemaDay, announced);
  }

  bool hasShows(Film film) => _firstByCinema[film.id]?.isNotEmpty ?? false;

  bool isInSala(Film film) {
    final first = data.firstShowDays[film.id];
    return film.inSala || (film.inUscita && first != null && first.compareTo(today) <= 0);
  }

  bool isInUscita(Film film) => film.inUscita && !isInSala(film);

  String? inSalaSince(Film film) => film.inSala ? film.since : (isInSala(film) ? data.firstShowDays[film.id] : null);

  /// Today's remaining shows, or the next day's: null when the film has no shows left.
  NextShows? nextShows(Film film) {
    final byDay = _upcoming[film.id];
    if (byDay == null || byDay.isEmpty) return null;
    final first = (byDay.keys.toList()..sort()).first;
    return NextShows(first, byDay[first]!);
  }

  /// The film's shows still to come on [onDay], by cinema and sala (null: none).
  NextShows? showsOn(Film film, String onDay) {
    final byCinema = _upcoming[film.id]?[onDay];
    return byCinema == null ? null : NextShows(onDay, byCinema);
  }

  /// The days with shows of the film still to come, in order.
  List<String> daysOf(Film film) => [...?_upcoming[film.id]?.keys]..sort();

  /// Today, and the next days with shows of the films in theaters, in order.
  List<String> get days =>
      ({today, for (final f in data.films) if (isInSala(f)) ...?_upcoming[f.id]?.keys}.toList()..sort());

  /// The cinemas with shows or announcements of the film, the first date first.
  List<CinemaRelease> cinemaReleases(Film film) {
    final shows = _firstByCinema[film.id] ?? {};
    final list = [for (final e in shows.entries) CinemaRelease(e.key, e.value)];
    for (final e in (_announced[film.id] ?? <String, List<String>>{}).entries) {
      if (shows.containsKey(e.key)) continue;
      final dates = [...e.value]..sort();
      list.add(CinemaRelease(e.key, dates.isEmpty ? null : dates.first, announced: true));
    }
    list.sort((a, b) {
      if ((a.date == null) != (b.date == null)) return a.date == null ? 1 : -1;
      final byDate = (a.date ?? '').compareTo(b.date ?? '');
      return byDate != 0 ? byDate : a.cinema.compareTo(b.cinema);
    });
    return list;
  }

  /// Films in theaters with shows still to come (the "In sala" count of the menu).
  List<Film> get inSala => [for (final f in data.films) if (isInSala(f) && hasShows(f)) f];

  /// Films coming out that some cinema shows or announces (the "In uscita" count).
  List<Film> get inUscita => [for (final f in data.films) if (isInUscita(f) && cinemaReleases(f).isNotEmpty) f];
}

/// {sala: shows} -> salas sorted by first show, each with its shows in order and without repeats.
List<MapEntry<String, List<UpcomingShow>>> sortedSalas(Map<String, List<UpcomingShow>> bySala) {
  final salas = [
    for (final e in bySala.entries)
      MapEntry(e.key, {for (final s in e.value) s.start: s}.values.toList()..sort((a, b) => a.start.compareTo(b.start))),
  ];
  salas.sort((a, b) {
    final byStart = a.value.first.start.compareTo(b.value.first.start);
    return byStart != 0 ? byStart : a.key.compareTo(b.key);
  });
  return salas;
}
