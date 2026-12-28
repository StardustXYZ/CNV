/// Places on the map and how far they are, in a straight line.
library;

import 'dart:math' as math;
import '../l10n/dates.dart';
import '../l10n/tr.dart';

typedef Place = ({double lat, double lon});

/// A place from two values of data.json; null when one is missing or out of the world.
Place? placeOf(Object? lat, Object? lon) =>
    lat is num && lon is num && lat.abs() <= 85 && lon.abs() <= 180 ? (lat: lat.toDouble(), lon: lon.toDouble()) : null;

/// Within about a kilometre: a browser may give the exact place even when it is not asked for.
Place approximate(Place p) => (lat: (p.lat * 100).round() / 100, lon: (p.lon * 100).round() / 100);

/// The kilometres between two places, on the surface of the Earth.
double kmBetween(Place a, Place b) {
  double rad(double degrees) => degrees * math.pi / 180;
  final dLat = math.sin(rad(b.lat - a.lat) / 2), dLon = math.sin(rad(b.lon - a.lon) / 2);
  final h = dLat * dLat + math.cos(rad(a.lat)) * math.cos(rad(b.lat)) * dLon * dLon;
  return 2 * 6371 * math.asin(math.min(1, math.sqrt(h)));
}

/// "2,2 km", "14 km", "meno di 1 km": the position is approximate, metres would be made up.
String formatKm(double km) => switch (km) {
      < 1 => tr.lessThanKm,
      < 9.95 => '${km.toStringAsFixed(1).replaceAll('.', dateWords.decimal)} km',
      _ => '${km.round()} km',
    };
