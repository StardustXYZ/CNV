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

/// "Watchlist": films marked V or ? that left the cinemas, to add to the watchlist on Letterboxd.
class WatchlistPage extends StatelessWidget {
  const WatchlistPage({super.key, required this.store, this.scroll});

  final DataStore store;
  final ScrollController? scroll; // to go back to the top (tap on the open tab)

  @override
  Widget build(BuildContext context) {
    final data = store.data!;
    final personal = PersonalScope.of(context);
    final today = programmeDay(store.now);
    final watch = watchlistFilms(data, personal);
    final ready = toExport(data, personal);
    final missing = [for (final f in watch) if (!personal.exported.containsKey(f.id) && f.tmdbId == null) f];
    final done = [for (final f in watch) if (personal.exported.containsKey(f.id)) f]
      ..sort((a, b) => personal.exported[b.id]!.compareTo(personal.exported[a.id]!));

    return RefreshIndicator(
      onRefresh: store.refresh,
      child: ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(CnvSizes.pageMargin, 8, CnvSizes.pageMargin, 24),
        children: [
          Semantics(
            header: true,
            child: Text('WATCHLIST', semanticsLabel: 'Watchlist', style: CnvText.pageTitle),
          ),
          const SizedBox(height: 6),
          if (ready.isEmpty && missing.isEmpty)
            const EmptyPage(
              icon: Icons.bookmark_outline,
              text: 'Nessun film da esportare per ora.',
              detail: 'Quando un film che vuoi vedere, o su cui sei indeciso, esce da tutte le sale, apparirà qui.',
            )
          else ...[
            Text(
              'Film usciti dalle sale che volevi vedere, da aggiungere alla watchlist di Letterboxd.',
              style: CnvText.body.copyWith(color: CnvColors.textMuted),
            ),
            const SizedBox(height: 16),
          ],
          if (ready.isNotEmpty) ...[
            ExportSteps(
              count: ready.length,
              note: 'usciti dalle sale, non ancora visti',
              downloadLabel: 'Scarica CSV per Letterboxd',
              importNote: 'Nella tua watchlist, con l’importazione da CSV.',
              onDownload: () => shareTextFile(context, 'letterboxd_watchlist_$today.csv', watchlistCsv(ready), 'text/csv'),
              onImported: () async {
                if (await confirmImported(context)) await personal.markExported([for (final f in ready) f.id], today);
              },
            ),
            const SizedBox(height: 22),
            const SectionTitle('Da esportare', margin: EdgeInsets.zero),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: CnvColors.surface,
                borderRadius: BorderRadius.circular(CnvSizes.cardRadius),
              ),
              child: Column(
                children: [
                  for (final (i, f) in ready.indexed) ...[
                    if (i > 0) const Divider(height: 29, thickness: 1, color: CnvColors.border),
                    _WatchRow(film: f, vote: personal.vote(f.id)!, today: today, onTap: () => _open(context, f.id)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (missing.isNotEmpty) MissingTmdbNotice(films: missing),
          if (done.isNotEmpty)
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: Material(
                color: Colors.transparent,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(CnvSizes.cardRadius),
                  side: const BorderSide(color: CnvColors.border),
                ),
                child: ExpansionTile(
                  leading: const Icon(Icons.folder_outlined, size: 20, color: CnvColors.textMuted),
                  title: Text('Già esportati (${done.length})', style: CnvText.body),
                  children: [
                    for (final f in done)
                      ListTile(
                        title: Text(f.year != null ? '${f.title} (${f.year})' : f.title, style: CnvText.body),
                        subtitle: Text('esportato ${formatDay(personal.exported[f.id]!, today)}', style: CnvText.secondary),
                        trailing: TextButton(
                          onPressed: () => personal.exportAgain(f.id),
                          child: const Text('Esporta di nuovo'),
                        ),
                        onTap: () => _open(context, f.id),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _open(BuildContext context, int id) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => FilmPage(film: store.data!.filmsById[id]!, store: store)));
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
    final color = vote == 'V' ? CnvColors.green : CnvColors.yellow; // as the vote buttons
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
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(voteIcons[vote], size: 15, color: color),
                          const SizedBox(width: 6),
                          Text(
                            voteTitles[vote]!,
                            style: CnvText.small.copyWith(fontWeight: FontWeight.w600, color: color),
                          ),
                        ],
                      ),
                    ),
                    if (film.left != null)
                      Text('Uscito dalle sale il ${longDate(film.left!, today)}', style: CnvText.secondary),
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
