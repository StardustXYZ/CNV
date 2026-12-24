import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../data/programme.dart';
import '../data/repository.dart';
import '../data/schedule.dart';
import '../theme.dart';
import '../widgets/bottom_padding.dart';
import '../widgets/cinema_motion.dart';
import '../widgets/day_row.dart';
import '../widgets/film_widgets.dart';
import '../widgets/poster_glow.dart';
import '../widgets/vote_buttons.dart';
import '../widgets/wide.dart';
import 'cinema_page.dart';

/// One film: poster, data, votes, and the shows still to come on the chosen day, by cinema.
class FilmPage extends StatefulWidget {
  const FilmPage({super.key, required this.film, required this.store});

  final Film film;
  final DataStore store;

  /// Above the title: since when it is in theaters, when it comes out, or when it left.
  static String statusLine(Film film, List<CinemaRelease> releases, String today, {String? inSalaSince}) {
    final since = inSalaSince ?? (film.inSala ? film.since : null);
    if (since != null) return 'In sala dal ${longDate(since, today)}';
    if (film.inUscita) {
      final first = releases.where((r) => r.date != null).map((r) => r.date!).firstOrNull;
      return first != null ? 'In uscita dal ${longDate(first, today)}' : 'In uscita, data da definire';
    }
    if (film.status == 'uscito' && film.left != null) return 'Uscito dalle sale il ${longDate(film.left!, today)}';
    if (film.status == 'uscito' && film.since == null) return 'Non è arrivato in sala';
    return '';
  }

  @override
  State<FilmPage> createState() => _FilmPageState();
}

class _FilmPageState extends State<FilmPage> {
  static const _gap = 16.0; // between one part of the page and the next

  String? _day; // null: the first one with shows
  final _scrolled = ValueNotifier(0.0); // the colors behind the poster follow the page
  bool _wide = false; // on a PC: two columns, the margins are those of the columns

  @override
  void dispose() {
    _scrolled.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification scroll) {
    if (scroll.depth == 0) _scrolled.value = scroll.metrics.pixels;
    return false;
  }

  /// A part of the page, with its margins.
  Widget _block(Widget child, {double top = 0, double gap = _gap}) {
    final side = _wide ? 0.0 : CnvSizes.pageMargin;
    return Padding(padding: EdgeInsets.fromLTRB(side, top, side, gap), child: child);
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final data = store.mine!;
        // The fresh data after a refresh; a film only in the cinemas not followed is in the whole data
        final here = data.filmsById[widget.film.id];
        final film = here ?? store.data!.filmsById[widget.film.id] ?? widget.film;
        final notHere = here == null && store.data!.filmsById.containsKey(film.id);
        final programme = Programme.build(data, store.now);
        final today = programme.day;
        final releases = programme.cinemaReleases(film);
        final elsewhere = [for (final r in releases) if (r.announced) r];
        final days = programme.daysOf(film);
        final status = notHere
            ? 'Non nei tuoi cinema'
            : FilmPage.statusLine(film, releases, programme.today, inSalaSince: programme.inSalaSince(film));
        _wide = isWide(context);
        // The film: poster, votes, credits and plot
        final about = [
          _block(_heading(context, film, status), top: 8),
          _block(VoteButtons(film: film, data: store.data!, today: today, hidden: store.myCinemas.hidden, look: VoteLook.tall)),
          if (film.director != null || film.cast != null || film.plot != null)
            _block(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (film.director case final d?) _Credit(label: 'Regia', names: d),
                  if (film.cast case final c?) _Credit(label: 'Con', names: c),
                  if (film.plot case final p?) PlotText(p),
                ],
              ),
            ),
        ];
        // Where and when to see it
        final where = [
          if (days.isEmpty)
            _block(
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: CnvColors.surface,
                  borderRadius: BorderRadius.circular(CnvSizes.cardRadius),
                ),
                child: Text(
                  notHere ? 'Nessuno spettacolo nei tuoi cinema.\nLi scegli in Profilo.' : _noShows(film, programme),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            ..._shows(context, film, programme, days),
          if (elsewhere.isNotEmpty) _block(_elsewhere(data, elsewhere, today, also: days.isNotEmpty)),
          if (_sitePages(data, film, releases) case final pages when pages.isNotEmpty) ...[
            _block(const SectionTitle('Sui siti dei cinema', margin: EdgeInsets.zero), top: 6, gap: 10),
            _block(
              Text(
                'La scheda del film sul sito di ogni cinema che lo proietta o lo annuncia.',
                style: CnvText.secondary,
              ),
            ),
            _block(
              Wrap(
                key: const ValueKey('sites'),
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in pages)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(64, CnvSizes.touchTarget),
                        backgroundColor: CnvColors.surface2,
                        foregroundColor: CnvColors.text,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      onPressed: () => openLink(context, p.value),
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: Text(data.cinemasBySlug[p.key]?.nameOnly ?? p.key),
                    ),
                ],
              ),
            ),
          ],
        ];
        return Title(
          title: '${film.title} · CNV',
          color: CnvColors.background,
          child: ColoredBox(
            color: CnvColors.background,
            child: NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: switch (film.poster) {
                      final url? => PosterGlow(url: url, scrolled: _scrolled),
                      null => const SizedBox.shrink(),
                    },
                  ),
                  Scaffold(
                    backgroundColor: Colors.transparent,
                    appBar: AppBar(
                      toolbarHeight: 60,
                      backgroundColor: Colors.transparent,
                      titleSpacing: 0,
                      title: const Text('Film'),
                      actions: [
                        Builder(
                          builder: (context) => IconButton(
                            tooltip: 'Condividi',
                            icon: const Icon(Icons.share_outlined, size: 20),
                            onPressed: () => _share(context, film),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ),
                    body: ClapRefresh(
                      onRefresh: store.refresh,
                      // On a PC: the film on the left, the shows on the right
                      child: _wide
                          ? WideColumns(
                              sideWidth: null,
                              side: [Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: about)],
                              main: [Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: where)],
                            )
                          : ListView(
                              padding: EdgeInsets.only(top: 8, bottom: BottomPadding.of(context, minimum: 24)),
                              children: [...about, ...where],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// The poster, and next to it since when it is in theaters, the title and the data.
  Widget _heading(BuildContext context, Film film, String status) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Poster(url: film.poster, width: 129),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (status.isNotEmpty) ...[
                Text(
                  status.toUpperCase(),
                  semanticsLabel: status,
                  style: CnvText.small.copyWith(fontWeight: FontWeight.w600, letterSpacing: 1.4, color: CnvColors.text),
                ),
                const SizedBox(height: 6),
              ],
              Semantics(
                header: true,
                child: Text(film.title.toUpperCase(), semanticsLabel: film.title, style: CnvText.filmTitle),
              ),
              const SizedBox(height: 6),
              FilmMeta(film: film, style: CnvText.body, badge: CnvColors.text),
              if (film.tmdbId != null)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    foregroundColor: CnvColors.text,
                    textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  onPressed: () => openLink(context, _tmdbPage(film)),
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.open_in_new, size: 15),
                  label: const Text('Scheda su TMDB'),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// "Spettacoli": the days, and the cinemas of the chosen one, the earliest show first.
  List<Widget> _shows(BuildContext context, Film film, Programme programme, List<String> days) {
    final day = days.contains(_day) ? _day! : days.first;
    DateTime firstStart(Map<String, List<UpcomingShow>> bySala) => sortedSalas(bySala).first.value.first.start;
    final cinemas = programme.showsOn(film, day)!.byCinema.entries.toList()
      ..sort((a, b) => firstStart(a.value).compareTo(firstStart(b.value)));
    return [
      _block(const SectionTitle('Spettacoli', margin: EdgeInsets.zero), top: 6, gap: 10),
      _block(
        Text("Tocca un orario per aprire la pagina d'acquisto sul sito del cinema.", style: CnvText.secondary),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: _gap),
        child: DayRow(
          margin: _wide ? 0 : CnvSizes.pageMargin,
          days: days,
          today: programme.today,
          selected: day,
          onSelected: (d) => setState(() => _day = d),
        ),
      ),
      for (final c in cinemas)
        _block(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Divider(height: 1, thickness: 1, color: CnvColors.border),
              const SizedBox(height: 6),
              CinemaName(cinema: programme.data.cinemasBySlug[c.key], slug: c.key, store: widget.store),
              TimePills(bySala: c.value, showEnd: true),
            ],
          ),
        ),
    ];
  }

  /// The cinemas that only announce the film; [also]: others already show it.
  Widget _elsewhere(CnvData data, List<CinemaRelease> releases, String today, {required bool also}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: CnvColors.accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(CnvSizes.buttonRadius),
      ),
      child: Row(
        children: [
          Icon(Icons.file_download_outlined, size: 20, color: CnvColors.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: also ? 'In arrivo anche al ' : 'In arrivo al '),
                for (final (i, r) in releases.indexed) ...[
                  if (i > 0) const TextSpan(text: ', '),
                  TextSpan(
                    text: data.cinemasBySlug[r.cinema]?.nameOnly ?? r.cinema,
                    style: TextStyle(color: CnvColors.text),
                  ),
                  if (r.date != null) TextSpan(text: ' (dal ${longDate(r.date!, today)})'),
                ],
              ]),
              style: CnvText.body.copyWith(color: CnvColors.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  static String _tmdbPage(Film film) => 'https://www.themoviedb.org/movie/${film.tmdbId}';

  /// The title, with the TMDB page when there is one.
  static Future<void> _share(BuildContext context, Film film) async {
    final box = context.findRenderObject() as RenderBox?; // on an iPad the panel opens from the button
    await SharePlus.instance.share(ShareParams(
      text: film.tmdbId == null ? film.title : '${film.title}\n${_tmdbPage(film)}',
      sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ));
  }

  /// cinema -> the film's page on its site: the cinemas with the soonest date first, as above.
  static List<MapEntry<String, String>> _sitePages(CnvData data, Film film, List<CinemaRelease> releases) {
    final pages = data.sitePages[film.id] ?? const <String, String>{};
    final order = [for (final r in releases) r.cinema, for (final c in data.cinemas) c.slug];
    return [
      for (final slug in {...order, ...pages.keys})
        if (pages[slug] case final url?) MapEntry(slug, url),
    ];
  }

  static String _noShows(Film film, Programme programme) {
    final data = programme.data;
    final today = programme.today;
    if (programme.isInSala(film) && film.lastSeen != null) {
      final days = film.event ? data.settings.daysToUscitoEvento : data.settings.daysToUscito;
      return 'Nessuno spettacolo in programma.\nEsce dalle sale il ${longDate(addDays(film.lastSeen!, days), today)} se non ricompare.';
    }
    return 'Nessuno spettacolo in programma.';
  }
}

class _Credit extends StatelessWidget {
  const _Credit({required this.label, required this.names});

  final String label;
  final String names;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text.rich(TextSpan(children: [
          TextSpan(text: '$label: ', style: TextStyle(color: CnvColors.textMuted)),
          TextSpan(text: names),
        ]), style: CnvText.body),
      );
}

/// The plot, a few lines and "Altro" to read all of it.
class PlotText extends StatefulWidget {
  const PlotText(this.text, {super.key});

  final String text;

  @override
  State<PlotText> createState() => _PlotTextState();
}

class _PlotTextState extends State<PlotText> {
  static const _lines = 4;
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(CnvText.body); // as it is drawn, to measure it
    return LayoutBuilder(builder: (context, size) {
      final painter = TextPainter(
        text: TextSpan(text: widget.text, style: style),
        maxLines: _lines,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: size.maxWidth);
      final long = painter.didExceedMaxLines;
      painter.dispose();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.text, style: style, maxLines: _open ? null : _lines, overflow: _open ? null : TextOverflow.ellipsis),
          if (long)
            TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
              onPressed: () => setState(() => _open = !_open),
              child: Text(_open ? 'Meno' : 'Altro'),
            ),
        ],
      );
    });
  }
}
