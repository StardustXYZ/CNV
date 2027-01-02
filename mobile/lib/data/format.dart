/// Days and dates in words, as in the web version (formatDay and longDate in phone/app.js).
library;

import '../l10n/dates.dart';
import 'schedule.dart';

/// "oggi", "domani" or e.g. "lun 16/11".
String formatDay(String iso, String today) {
  if (iso == today) return dateWords.today;
  if (iso == addDays(today, 1)) return dateWords.tomorrow;
  final d = parseDay(iso);
  return '${shortWeekday(iso)} ${d.day}/${d.month}';
}

/// e.g. "16 novembre", with the year only when it is not the current one.
String longDate(String iso, String today) {
  final d = parseDay(iso);
  final text = '${d.day} ${dateWords.months[d.month - 1]}';
  return d.year == parseDay(today).year ? text : '$text ${d.year}';
}

/// e.g. "16 nov", for a day gone by: the year only when the same day could be of two years.
String shortDate(String iso, String today) {
  final d = parseDay(iso);
  final text = '${d.day} ${shortMonth(d.month).toLowerCase()}';
  return iso.compareTo(addDays(today, -300)) > 0 ? text : '$text ${d.year}';
}

/// e.g. "lun" and "lunedì".
String shortWeekday(String iso) => longWeekday(iso).substring(0, 3);
String longWeekday(String iso) => dateWords.weekdays[parseDay(iso).weekday - 1];

/// e.g. "1h 55m", "2h", "45m".
String formatRuntime(int minutes) {
  final h = minutes ~/ 60, m = minutes % 60;
  if (h == 0) return '${m}m';
  return m == 0 ? '${h}h' : '${h}h ${m.toString().padLeft(2, '0')}m';
}

/// e.g. "Nov" for 11.
String shortMonth(int month) => capitalize(dateWords.months[month - 1].substring(0, 3));

String capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// e.g. "Novembre" for 11.
String longMonth(int month) => capitalize(dateWords.months[month - 1]);
