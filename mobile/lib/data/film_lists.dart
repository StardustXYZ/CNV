/// The search by title and the films coming out, for the pages that list them.
library;

import 'models.dart';
import 'programme.dart';

/// Words of a title without accents, case and punctuation: "Città" is found by "citta".
String normalizeTitle(String text) {
  const accents = {'à': 'a', 'á': 'a', 'è': 'e', 'é': 'e', 'ì': 'i', 'í': 'i', 'ò': 'o', 'ó': 'o', 'ù': 'u', 'ú': 'u'};
  final lower = text.toLowerCase().split('').map((c) => accents[c] ?? c).join();
  return lower.replaceAll(RegExp(r'[^a-z0-9\s]'), '').replaceAll(RegExp(r'\s+'), ' ').trim();
}

bool titleMatches(Film film, String query) {
  final q = normalizeTitle(query);
  if (q.isEmpty) return true;
  return [film.title, film.rawTitle].any((t) => t != null && normalizeTitle(t).contains(q));
}

/// A film coming out, with its cinemas and its first known date (null: not announced yet).
class ComingFilm {
  const ComingFilm(this.film, this.releases, this.first);

  final Film film;
  final List<CinemaRelease> releases;
  final String? first;
}

/// The films coming out that a cinema shows or announces, the soonest first, undated last.
List<ComingFilm> comingFilms(Programme programme, String query) {
  final list = [
    for (final f in programme.data.films)
      if (programme.isInUscita(f) && titleMatches(f, query))
        if (programme.cinemaReleases(f) case final releases when releases.isNotEmpty)
          ComingFilm(f, releases, releases.where((r) => r.date != null).map((r) => r.date!).firstOrNull),
  ];
  list.sort((a, b) {
    if ((a.first == null) != (b.first == null)) return a.first == null ? 1 : -1;
    final byDate = (a.first ?? '').compareTo(b.first ?? '');
    return byDate != 0 ? byDate : a.film.title.compareTo(b.film.title);
  });
  return list;
}
