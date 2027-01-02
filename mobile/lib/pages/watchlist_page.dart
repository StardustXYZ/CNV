import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/letterboxd.dart';
import '../data/models.dart';
import '../data/personal.dart';
import '../data/repository.dart';
import '../data/schedule.dart';
import '../theme.dart';
import '../widgets/film_widgets.dart';
import '../widgets/letterboxd_widgets.dart';
import '../widgets/page_parts.dart';
import '../widgets/vote_buttons.dart';
import 'film_page.dart';
import '../l10n/tr.dart';

/// The Watchlist, for Profilo: the films marked V or ? that left the cinemas and, under them, the file to
/// add them to the watchlist on Letterboxd.
List<Widget> watchlistParts(
  BuildContext context,
  DataStore store, {
  required Key exportKey,
  required VoidCallback onExport,
}) {
  final data = store.data!;
  final personal = PersonalScope.of(context);
  final today = programmeDay(store.now);
  final watch = watchlistFilms(data, personal);
  final ready = toExport(data, personal);
  final elsewhere = elsewhereFilms(data, store.mine!, personal);
  final missing = [for (final f in watch) if (!personal.exported.containsKey(f.id) && f.tmdbId == null) f];
  final done = [for (final f in watch) if (personal.exported.containsKey(f.id)) f]
    ..sort((a, b) => personal.exported[b.id]!.compareTo(personal.exported[a.id]!));

  void open(int id) {
    final film = store.data?.filmsById[id];
    if (film == null) return; // gone with a refresh that came in meanwhile
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FilmPage(film: film, store: store)));
  }

  List<Widget> rows(List<Film> films) => [
    for (final (i, f) in films.indexed)
      CardRow(
        key: ValueKey(f.id),
        index: i,
        count: films.length,
        child: _WatchRow(film: f, vote: personal.vote(f.id)!, today: today, onTap: () => open(f.id)),
      ),
  ];
  final exported = Theme(
    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
    child: Material(
      color: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CnvSizes.cardRadius),
        side: BorderSide(color: CnvColors.border),
      ),
      child: ExpansionTile(
        leading: Icon(Icons.folder_outlined, size: 20, color: CnvColors.textMuted),
        title: Text(tr.alreadyExported(done.length), style: CnvText.body),
        children: [
          for (final f in done)
            ListTile(
              title: Text(f.year != null ? '${f.title} (${f.year})' : f.title, style: CnvText.body),
              subtitle: Text(tr.exportedOn(formatDay(personal.exported[f.id]!, today)), style: CnvText.secondary),
              trailing: TextButton(
                onPressed: () => personal.exportAgain(f.id),
                child: Text(tr.exportAgain),
              ),
              onTap: () => open(f.id),
            ),
        ],
      ),
    ),
  );

  return [
    if (ready.isEmpty && missing.isEmpty) EmptyPage(text: tr.nothingToExport, detail: tr.nothingToExportText),
    if (ready.isNotEmpty) ...[
      ListHeader(title: tr.outOfTheaters, toExport: ready.length, onExport: onExport),
      const SizedBox(height: 10),
      ...rows(ready),
      const SizedBox(height: 16),
    ],
    if (missing.isNotEmpty) MissingTmdbNotice(films: missing),
    if (ready.isNotEmpty) ...[
      ExportBox(
        key: exportKey,
        title: tr.forWatchlist(ready.length),
        how: tr.watchlistHow,
        site: 'https://letterboxd.com/',
        onDownload: () => shareTextFile(context, 'letterboxd_watchlist_$today.csv', watchlistCsv(ready), 'text/csv'),
        onImported: () async {
          if (await confirmImported(context)) await personal.markExported([for (final f in ready) f.id], today);
        },
      ),
      const SizedBox(height: 16),
    ],
    // Still in theaters, so not to export: but no other page lists them
    if (elsewhere.isNotEmpty) ...[
      SectionTitle(tr.notInYours, margin: EdgeInsets.zero),
      const SizedBox(height: 10),
      Text(tr.onlyInOff, style: CnvText.secondary),
      const SizedBox(height: 12),
      ...rows(elsewhere),
      const SizedBox(height: 16),
    ],
    if (done.isNotEmpty) exported,
  ];
}

/// A film to export: poster, title, its vote and since when it left the cinemas.
class _WatchRow extends StatelessWidget {
  const _WatchRow({required this.film, required this.vote, required this.today, required this.onTap});

  final Film film;
  final String vote;
  final String today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Row(
        children: [
          Poster(url: film.poster, width: 55),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(film.title.toUpperCase(), semanticsLabel: film.title, style: CnvText.section),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    VoteBadge(vote),
                    if (film.left != null)
                      Text(tr.leftOn(longDate(film.left!, today)), style: CnvText.secondary),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
