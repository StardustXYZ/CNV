/// The data published every night by GitHub as data.json (app/export_static.py).
///
/// Dates are kept as "YYYY-MM-DD" strings, as in the file: they compare in the right
/// order and need no time zone. Fields missing from an older file get a safe default.
///
/// The phones already installed read the new file every night, even when it comes from a
/// newer backend. So each record is read on its own: a broken one (a field missing, of
/// another type or badly written) is left out and counted in [CnvData.skippedRecords],
/// instead of losing the whole file. Only a file without "generated_at" is refused.
library;

import 'places.dart';
import 'schedule.dart';

/// The highest data.json layout this app understands (SCHEMA_VERSION in app/export_static.py).
const supportedSchemaVersion = 1;

final _dayPattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
final _timePattern = RegExp(r'^(\d{2}):(\d{2})$');

/// A real day: Dart would quietly turn 2026-02-31 into 3 March.
bool _isDay(Object? v) {
  final m = v is String ? _dayPattern.firstMatch(v) : null;
  if (m == null) return false;
  final y = int.parse(m[1]!), mo = int.parse(m[2]!), d = int.parse(m[3]!);
  final date = DateTime(y, mo, d);
  return date.year == y && date.month == mo && date.day == d;
}

/// A real time of day, 00:00 to 23:59.
bool _isTime(Object? v) {
  final m = v is String ? _timePattern.firstMatch(v) : null;
  return m != null && int.parse(m[1]!) < 24 && int.parse(m[2]!) < 60;
}

int _int(Object? v, String field) => v is int ? v : throw FormatException('"$field" non è un numero: $v');
String _text(Object? v, String field) => v is String ? v : throw FormatException('"$field" non è un testo: $v');
String _dayText(Object? v, String field) => _isDay(v) ? v as String : throw FormatException('"$field" non è un giorno: $v');
String _timeText(Object? v, String field) =>
    _isTime(v) ? v as String : throw FormatException('"$field" non è un orario: $v');

int? _optInt(Object? v) => v is int ? v : null;
String? _optText(Object? v) => v is String ? v : null;
String? _optDay(Object? v) => _isDay(v) ? v as String : null;
Map<String, dynamic>? _map(Object? v) => v is Map<String, dynamic> ? v : null;

class Cinema {
  const Cinema({required this.slug, required this.name, required this.url, this.place});

  final String slug;
  final String name; // "Cinema Unical (Rende)"
  final String url;
  final Place? place; // for the map; null in the files written before it was added

  static final _cityAtEnd = RegExp(r'^(.+?)\s*\(([^()]+)\)$');

  /// "Cinema Unical", without the town.
  String get nameOnly => _cityAtEnd.firstMatch(name)?.group(1) ?? name;

  /// "Rende" (null when the name does not say it).
  String? get city => _cityAtEnd.firstMatch(name)?.group(2);

  factory Cinema.fromJson(Map<String, dynamic> j) => Cinema(
        slug: _text(j['slug'], 'slug'),
        name: _text(j['name'], 'name'),
        url: _optText(j['url']) ?? '',
        place: placeOf(j['lat'], j['lon']),
      );
}

/// Where the images of the map come from, and who has to be named on it.
class MapSource {
  const MapSource({required this.tiles, required this.credit});

  final String tiles;
  final String credit;

  /// Used when data.json does not say it, or says it badly.
  static const openStreetMap = MapSource(
    tiles: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    credit: '© OpenStreetMap contributors',
  );

  factory MapSource.fromJson(Object? v) {
    final j = _map(v);
    final tiles = _optText(j?['tiles']) ?? '', credit = _optText(j?['credit'])?.trim() ?? '';
    final whole = tiles.startsWith('https://') && const ['{z}', '{x}', '{y}'].every(tiles.contains);
    // The address and the name go together: never the map of one with the name of another
    return whole && credit.isNotEmpty ? MapSource(tiles: tiles, credit: credit) : openStreetMap;
  }
}

class Film {
  const Film({
    required this.id,
    required this.title,
    required this.status,
    this.rawTitle,
    this.tmdbId,
    this.poster,
    this.year,
    this.genre,
    this.runtime,
    this.event = false,
    this.lastSeen,
    this.left,
    this.since,
    this.at = const {},
    this.plot,
    this.director,
    this.cast,
  });

  final int id;
  final String title; // TMDB title when the match is sure, else the cinema's
  final String? rawTitle; // the cinema's title, when different (for the search)
  final String status; // "in_sala" | "in_uscita" | "uscito"
  final int? tmdbId;
  final String? poster;
  final int? year;
  final String? genre;
  final int? runtime; // minutes
  final bool event;
  final String? lastSeen;
  final String? left; // day it left theaters
  final String? since; // first day shown in the area

  /// Cinema -> its first day there, and its latest day there up to the day of the file.
  /// Empty in the files written before it was added.
  final Map<String, (String, String?)> at;
  final String? plot; // from TMDB, in Italian or else in English
  final String? director; // "A, B" when more than one
  final String? cast; // the main actors, "A, B, C"

  bool get inSala => status == 'in_sala';
  bool get inUscita => status == 'in_uscita';

  /// The same film with another status and first day.
  Film _moved(String status, String? since) => Film(
        id: id,
        title: title,
        rawTitle: rawTitle,
        status: status,
        tmdbId: tmdbId,
        poster: poster,
        year: year,
        genre: genre,
        runtime: runtime,
        event: event,
        lastSeen: lastSeen,
        left: left,
        since: since,
        at: at,
        plot: plot,
        director: director,
        cast: cast,
      );

  /// Id, title and status are needed; any other field written badly is left empty.
  factory Film.fromJson(Map<String, dynamic> j) => Film(
        id: _int(j['id'], 'id'),
        title: _text(j['title'], 'title'),
        rawTitle: _optText(j['raw']),
        status: _text(j['status'], 'status'),
        tmdbId: _optInt(j['tmdb']),
        poster: _optText(j['poster']),
        year: _optInt(j['year']),
        genre: _optText(j['genre']),
        runtime: _optInt(j['runtime']),
        event: j['event'] == true,
        lastSeen: _optDay(j['last_seen']),
        left: _optDay(j['left']),
        since: _optDay(j['since']),
        at: {
          for (final e in (_map(j['at']) ?? const {}).entries)
            if (e.value case [final first, ...final rest] when _isDay(first))
              e.key: (first as String, _optDay(rest.firstOrNull)),
        },
        plot: _optText(j['plot']),
        director: _optText(j['director']),
        cast: _optText(j['cast']),
      );
}

/// One screening, as listed by a cinema's site.
class Show {
  const Show({
    required this.filmId,
    required this.cinema,
    required this.day,
    required this.time,
    this.sala = '',
    this.url = '',
    this.originalLanguage = false,
    this.age,
  });

  final int filmId;
  final String cinema; // cinema slug
  final String day; // programme day: shows before 06:00 run the night after
  final String time; // "HH:MM"
  final String sala;
  final String url; // the purchase page, else the film's page on the cinema site
  final bool originalLanguage; // V.O., usually with Italian subtitles
  final int? age; // age limit (14, 18) when the cinema gives it

  /// Day and time are checked here: the pages turn them into dates without asking again.
  factory Show.fromJson(Map<String, dynamic> j) => Show(
        filmId: _int(j['f'], 'f'),
        cinema: _text(j['c'], 'c'),
        day: _dayText(j['d'], 'd'),
        time: _timeText(j['t'], 't'),
        sala: _optText(j['s']) ?? '',
        url: _optText(j['u']) ?? '',
        originalLanguage: j['vo'] == true,
        age: _optInt(j['age']),
      );
}

/// A film announced by a cinema ("prossimamente"), maybe with a date.
class Announcement {
  const Announcement({required this.filmId, required this.cinema, this.date});

  final int filmId;
  final String cinema;
  final String? date;

  factory Announcement.fromJson(Map<String, dynamic> j) =>
      Announcement(filmId: _int(j['f'], 'f'), cinema: _text(j['c'], 'c'), date: _optDay(j['d']));
}

class DataSettings {
  const DataSettings({this.daysToUscito = 7, this.daysToUscitoEvento = 3, this.showExtraMinutes = 10});

  final int daysToUscito;
  final int daysToUscitoEvento;
  final int showExtraMinutes; // ads and trailers before the film

  factory DataSettings.fromJson(Map<String, dynamic>? j) => DataSettings(
        daysToUscito: _optInt(j?['days_to_uscito']) ?? 7,
        daysToUscitoEvento: _optInt(j?['days_to_uscito_evento']) ?? 3,
        showExtraMinutes: _optInt(j?['show_extra_minutes']) ?? 10,
      );
}

class CnvData {
  CnvData({
    required this.generatedAt,
    required this.settings,
    required this.cinemas,
    required this.films,
    required this.shows,
    required this.announcements,
    this.schemaVersion = 1,
    this.map = MapSource.openStreetMap,
    this.merged = const {},
    this.notUpdated = const {},
    this.sitePages = const {},
    this.skippedRecords = 0,
  })  : filmsById = {for (final f in films) f.id: f},
        cinemasBySlug = {for (final c in cinemas) c.slug: c};

  final DateTime generatedAt;
  final int schemaVersion; // 1 for the files written before it was added
  final DataSettings settings;
  final MapSource map;
  final List<Cinema> cinemas;
  final List<Film> films;
  final List<Show> shows;
  final List<Announcement> announcements;
  final Map<int, int> merged; // duplicate merged by the sync -> the film that absorbed it
  final Map<String, String?> notUpdated; // cinema whose site did not answer -> last good day
  final Map<int, Map<String, String>> sitePages; // film -> cinema -> the film's page on its site
  final int skippedRecords; // records of the file left out because they could not be read
  final Map<int, Film> filmsById;
  final Map<String, Cinema> cinemasBySlug;

  /// La prima data nel programma scaricato, prima dei filtri per cinema e orario.
  /// [Film.since] può riferirsi a una proiezione di mesi fa.
  late final Map<int, String> firstShowDays = _firstShowDays();

  Map<int, String> _firstShowDays() {
    final first = <int, String>{};
    for (final show in shows) {
      final known = first[show.filmId];
      if (known == null || show.day.compareTo(known) < 0) first[show.filmId] = show.day;
    }
    return first;
  }

  /// The data as seen by who does not follow the cinemas [hidden]: their shows and
  /// announcements are not there, nor the films that only they have. Status and first day of
  /// a film are those of the whole area: here they become those of the cinemas followed.
  CnvData following(Set<String> hidden) {
    final kept = [for (final c in cinemas) if (!hidden.contains(c.slug)) c];
    if (kept.isEmpty || kept.length == cinemas.length) return this;
    final today = isoDate(generatedAt.toLocal());
    final mine = <int, String>{}, others = <int, String>{}; // film -> its first day, here and elsewhere
    final nowMine = <int>{}, nowOthers = <int>{}; // films with shows to come, or announced
    for (final s in shows) {
      final off = hidden.contains(s.cinema);
      final first = off ? others : mine;
      final known = first[s.filmId];
      if (known == null || s.day.compareTo(known) < 0) first[s.filmId] = s.day;
      if (s.day.compareTo(today) >= 0) (off ? nowOthers : nowMine).add(s.filmId);
    }
    for (final a in announcements) {
      (hidden.contains(a.cinema) ? nowOthers : nowMine).add(a.filmId);
    }

    bool elsewhere(Film f) {
      if (f.status == 'uscito' || nowMine.contains(f.id)) return false;
      if (nowOthers.contains(f.id)) return true;
      if (f.at.isNotEmpty) return f.at.keys.every(hidden.contains);
      // Nothing left anywhere: where it was shown, as far as the file says
      final pages = sitePages[f.id]?.keys ?? const <String>[];
      if (mine.containsKey(f.id) || pages.any((c) => !hidden.contains(c))) return false;
      return others.containsKey(f.id) || pages.isNotEmpty;
    }

    // Its status here, with the rule of the server: in sala with a show today or in the last
    // days, else to come when there is something to come
    Film withDays(Film f) {
      if (f.status == 'uscito' || !f.at.keys.any(hidden.contains)) return f;
      final days = [for (final e in f.at.entries) if (!hidden.contains(e.key)) e.value];
      final first = days.isEmpty ? null : days.map((d) => d.$1).reduce((a, b) => a.compareTo(b) < 0 ? a : b);
      final gone = f.event ? settings.daysToUscitoEvento : settings.daysToUscito;
      final oldest = isoDate(DateTime.parse(today).subtract(Duration(days: gone, hours: -12)));
      final recent = days.any((d) => d.$2 != null && d.$2!.compareTo(oldest) >= 0);
      return f._moved(f.inSala && !recent && nowMine.contains(f.id) ? 'in_uscita' : f.status, first);
    }

    Film seenFromHere(Film f) {
      if (f.at.isNotEmpty) return withDays(f);
      final here = mine[f.id], there = others[f.id];
      if (there == null) return f;
      if (f.inSala) {
        final toCome = here == null ? nowMine.contains(f.id) : here.compareTo(today) > 0 && there.compareTo(here) < 0;
        return toCome ? f._moved('in_uscita', null) : f;
      }
      return f.inUscita && f.since == firstShowDays[f.id] && f.since != here ? f._moved(f.status, here) : f;
    }

    return CnvData(
      generatedAt: generatedAt,
      schemaVersion: schemaVersion,
      map: map,
      settings: settings,
      cinemas: kept,
      films: [for (final f in films) if (!elsewhere(f)) seenFromHere(f)],
      shows: [for (final s in shows) if (!hidden.contains(s.cinema)) s],
      announcements: [for (final a in announcements) if (!hidden.contains(a.cinema)) a],
      merged: merged,
      notUpdated: {for (final e in notUpdated.entries) if (!hidden.contains(e.key)) e.key: e.value},
      sitePages: {
        for (final e in sitePages.entries)
          e.key: {for (final p in e.value.entries) if (!hidden.contains(p.key)) p.key: p.value},
      },
      skippedRecords: skippedRecords,
    );
  }

  /// The file comes from a backend newer than this app: some data may be missing.
  bool get newerThanApp => schemaVersion > supportedSchemaVersion;

  factory CnvData.fromJson(Map<String, dynamic> j) {
    var skipped = 0;

    // One record at a time: a broken one is left out, the others stay. A list missing
    // from an older file is empty; a list turned into something else refuses the whole
    // file, so the copy on the phone is kept instead of being replaced by an empty one.
    List<T> each<T>(Object? list, T Function(Map<String, dynamic>) read) {
      final out = <T>[];
      if (list == null) return out;
      if (list is! List) throw FormatException('Una lista di data.json non è una lista: $list');
      for (final item in list) {
        try {
          out.add(read(item as Map<String, dynamic>));
        } catch (_) {
          skipped++;
        }
      }
      return out;
    }

    // A key written as null is broken, not missing from an older file
    for (final key in const ['cinemas', 'films', 'shows', 'coming', 'pages', 'settings', 'merged', 'not_updated']) {
      if (j.containsKey(key) && j[key] == null) throw FormatException('"$key" di data.json è vuoto (null)');
    }
    for (final key in const ['settings', 'merged', 'not_updated']) {
      if (j[key] != null && j[key] is! Map) throw FormatException('"$key" di data.json non è un elenco: ${j[key]}');
    }
    final merged = <int, int>{};
    for (final e in (_map(j['merged']) ?? const {}).entries) {
      final from = int.tryParse(e.key);
      final to = e.value;
      if (from != null && to is int) {
        merged[from] = to;
      } else {
        skipped++;
      }
    }
    final notUpdated = <String, String?>{
      for (final e in (_map(j['not_updated']) ?? const {}).entries) e.key: _optDay(e.value),
    };
    final sitePages = <int, Map<String, String>>{};
    for (final p in each(j['pages'], (p) => (f: _int(p['f'], 'f'), c: _text(p['c'], 'c'), u: _text(p['u'], 'u')))) {
      sitePages.putIfAbsent(p.f, () => {})[p.c] = p.u;
    }

    final generatedAt = DateTime.parse(_text(j['generated_at'], 'generated_at'));
    final cinemas = each(j['cinemas'], Cinema.fromJson);
    final films = each(j['films'], Film.fromJson);
    final shows = each(j['shows'], Show.fromJson);
    final announcements = each(j['coming'], Announcement.fromJson);
    return CnvData(
      generatedAt: generatedAt,
      schemaVersion: _optInt(j['schema_version']) ?? 1,
      settings: DataSettings.fromJson(_map(j['settings'])),
      map: MapSource.fromJson(j['map']),
      cinemas: cinemas,
      films: films,
      shows: shows,
      announcements: announcements,
      merged: merged,
      notUpdated: notUpdated,
      sitePages: sitePages,
      skippedRecords: skipped,
    );
  }
}
