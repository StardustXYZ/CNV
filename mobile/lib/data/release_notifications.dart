import 'dart:developer' as developer;

import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart';
import 'schedule.dart';
import '../l10n/tr.dart';

final _rome = _loadRome();

tz.Location _loadRome() {
  tzdata.initializeTimeZones();
  return tz.getLocation('Europe/Rome');
}

String romeDay(DateTime now) => isoDate(tz.TZDateTime.from(now, _rome));

/// Un avviso per mezzanotte, anche se escono più film nello stesso giorno.
class ReleaseNotice {
  ReleaseNotice(this.day, this.films);

  final String day;
  final List<Film> films;

  static const prefix = 'cnv-uscite:';
  int get id => int.parse(day.replaceAll('-', ''));
  String get payload => '$prefix${films.map((film) => film.id).join(',')}';
  String get title => films.length == 1 ? tr.outTodayOne(films.single.title) : tr.outTodayMany(films.length);
  String get body => films.map((film) => film.title).join(', ');

  tz.TZDateTime get midnight {
    final date = DateTime.parse(day);
    return tz.TZDateTime(_rome, date.year, date.month, date.day);
  }
}

/// Come in app/services/news.py, prima i V. Un annuncio senza orari e un ritorno
/// in sala dopo una vecchia proiezione non sono prime uscite.
List<ReleaseNotice> releasePlan(CnvData data, String today, String mode, Map<int, String> votes) {
  if (mode != 'all' && mode != 'v') return [];
  final byDay = <String, List<Film>>{};
  for (final film in data.films) {
    if (!film.inUscita || (mode == 'v' && votes[film.id] != 'V')) continue;
    final first = data.firstShowDays[film.id];
    if (first == null || first.compareTo(today) <= 0) continue;
    if (film.since != null && film.since != first) continue;
    (byDay[first] ??= []).add(film);
  }
  final notices = <ReleaseNotice>[];
  for (final day in byDay.keys.toList()..sort()) {
    final films = byDay[day]!
      ..sort((a, b) {
        final wanted = votes[a.id] == 'V';
        if (wanted != (votes[b.id] == 'V')) return wanted ? -1 : 1;
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      });
    notices.add(ReleaseNotice(day, films));
  }
  return notices;
}

typedef PendingNotice = ({String? title, String? body, String? payload});

abstract interface class ReleaseAlarms {
  Future<Map<int, PendingNotice>> pending();
  Future<void> schedule(ReleaseNotice notice);
  Future<void> cancel(int id);
}

/// Restituisce a Firebase solo i film per cui Android ha accettato l'avviso.
Future<Map<String, String>> syncReleases(
  ReleaseAlarms alarms,
  CnvData? data,
  String today,
  String mode,
  Map<int, String> votes,
) async {
  final plan = data == null ? <ReleaseNotice>[] : releasePlan(data, today, mode, votes);
  final pending = await alarms.pending();
  final wanted = {for (final notice in plan) notice.id};
  for (final entry in pending.entries) {
    final id = entry.key, payload = entry.value.payload;
    if (wanted.contains(id) || payload == null || !payload.startsWith(ReleaseNotice.prefix)) continue;
    // A mezzanotte Android può avere l'avviso ancora in coda per qualche minuto.
    if (id == int.parse(today.replaceAll('-', '')) && data != null && (mode == 'all' || mode == 'v')) {
      final ids = payload.substring(ReleaseNotice.prefix.length).split(',').map(int.tryParse);
      if (ids.every((key) => data.firstShowDays[key] == today && (mode == 'all' || votes[key] == 'V'))) continue;
    }
    await alarms.cancel(id);
  }
  final scheduled = <String, String>{};
  for (final notice in plan) {
    final old = pending[notice.id];
    if (old == null || old.payload != notice.payload || old.title != notice.title || old.body != notice.body) {
      try {
        await alarms.schedule(notice); // Lo stesso ID sostituisce l'avviso precedente.
      } catch (err) {
        developer.log('Avviso di uscita non programmato', error: err);
        if (old != null) await alarms.cancel(notice.id);
        continue;
      }
    }
    for (final film in notice.films) {
      scheduled['${film.id}'] = notice.day;
    }
  }
  return scheduled;
}
