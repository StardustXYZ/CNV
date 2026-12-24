import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/letterboxd.dart';
import '../data/models.dart';
import '../data/personal.dart';
import '../data/repository.dart';
import '../data/schedule.dart';
import '../theme.dart';
import '../widgets/cinema_motion.dart';
import '../widgets/film_widgets.dart';
import '../widgets/letterboxd_widgets.dart';
import '../widgets/page_parts.dart';
import '../widgets/vote_buttons.dart';
import '../widgets/wide.dart';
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
    final elsewhere = elsewhereFilms(data, store.mine!, personal);
    final missing = [for (final f in watch) if (!personal.exported.containsKey(f.id) && f.tmdbId == null) f];
    final done = [for (final f in watch) if (personal.exported.containsKey(f.id)) f]
      ..sort((a, b) => personal.exported[b.id]!.compareTo(personal.exported[a.id]!));

    final title = Semantics(
      header: true,
      child: Text('WATCHLIST', semanticsLabel: 'Watchlist', style: CnvText.pageTitle),
    );
    final empty = ready.isEmpty && missing.isEmpty;
    final intro = Text(
      'Film usciti dalle sale che volevi vedere, da aggiungere alla watchlist di Letterboxd.',
      style: CnvText.body.copyWith(color: CnvColors.textMuted),
    );
    final steps = ExportSteps(
      count: ready.length,
      note: 'usciti dalle sale, non ancora visti',
      downloadLabel: 'Scarica CSV per Letterboxd',
      importNote: 'Nella tua watchlist, con l’importazione da CSV.',
      onDownload: () => shareTextFile(context, 'letterboxd_watchlist_$today.csv', watchlistCsv(ready), 'text/csv'),
      onImported: () async {
        if (await confirmImported(context)) await personal.markExported([for (final f in ready) f.id], today);
      },
    );
    Widget rows(List<Film> films) => Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CnvColors.surface,
        borderRadius: BorderRadius.circular(CnvSizes.cardRadius),
      ),
      child: Column(
        children: [
          for (final (i, f) in films.indexed) ...[
            if (i > 0) Divider(height: 29, thickness: 1, color: CnvColors.border),
            _WatchRow(film: f, vote: personal.vote(f.id)!, today: today, onTap: () => _open(context, f.id)),
          ],
        ],
      ),
    );
    final list = rows(ready);
    // Still in theaters, so not to export: but no other page lists them
    final elsewherePart = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Non nei tuoi cinema', margin: EdgeInsets.zero),
        const SizedBox(height: 10),
        Text('Sono solo nei cinema che hai spento in Profilo.', style: CnvText.secondary),
        const SizedBox(height: 12),
        rows(elsewhere),
      ],
    );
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
    );

    const nothing = EmptyPage(
      text: 'Nessun film da esportare per ora.',
      detail: 'Quando un film che vuoi vedere, o su cui sei indeciso, esce da tutte le sale, apparirà qui.',
    );
    if (isWide(context) && empty && elsewhere.isEmpty) {
      return ClapRefresh(
        onRefresh: store.refresh,
        child: WidePage(controller: scroll, children: [title, const SizedBox(height: 6), nothing]),
      );
    }
    // On a PC: what to do on the left, the films on the right
    if (isWide(context)) {
      return ClapRefresh(
        onRefresh: store.refresh,
        child: WideColumns(
          controller: scroll,
          sideWidth: null,
          side: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [title, const SizedBox(height: 6), intro]),
            if (ready.isNotEmpty) steps,
          ],
          main: [
            if (ready.isNotEmpty) ...[const SectionTitle('Da esportare', margin: EdgeInsets.zero), list],
            if (missing.isNotEmpty) MissingTmdbNotice(films: missing),
            if (elsewhere.isNotEmpty) elsewherePart,
            if (done.isNotEmpty) exported,
          ],
        ),
      );
    }

    return ClapRefresh(
      onRefresh: store.refresh,
      child: ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(CnvSizes.pageMargin, 8, CnvSizes.pageMargin, 24),
        children: [
          title,
          const SizedBox(height: 6),
          if (empty)
            nothing
          else ...[
            intro,
            const SizedBox(height: 16),
          ],
          if (ready.isNotEmpty) ...[
            steps,
            const SizedBox(height: 22),
            const SectionTitle('Da esportare', margin: EdgeInsets.zero),
            const SizedBox(height: 16),
            list,
            const SizedBox(height: 16),
          ],
          if (missing.isNotEmpty) MissingTmdbNotice(films: missing),
          if (elsewhere.isNotEmpty) ...[elsewherePart, const SizedBox(height: 16)],
          if (done.isNotEmpty) exported,
        ],
      ),
    );
  }

  void _open(BuildContext context, int id) {
    final film = store.data?.filmsById[id];
    if (film == null) return; // gone with a refresh that came in meanwhile
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => FilmPage(film: film, store: store)));
  }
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
