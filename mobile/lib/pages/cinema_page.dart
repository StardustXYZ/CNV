import 'dart:async';

import 'package:flutter/material.dart';

import '../data/film_lists.dart';
import '../data/format.dart';
import '../data/models.dart';
import '../data/programme.dart';
import '../data/repository.dart';
import '../theme.dart';
import '../widgets/bottom_padding.dart';
import '../widgets/cinema_motion.dart';
import '../widgets/cinema_shapes.dart';
import '../widgets/day_row.dart';
import '../widgets/film_widgets.dart';
import '../widgets/page_parts.dart';
import '../widgets/spring_sheet.dart';
import '../widgets/vote_buttons.dart';
import 'film_page.dart';
import 'in_uscita_page.dart' show ComingCard;

/// Opens a cinema's page (from the choice of the cinema or by touching its name).
void openCinema(BuildContext context, String slug, DataStore store) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => CinemaPage(slug: slug, store: store)));

/// One cinema: the days its site lists, and the films of the chosen day with their shows.
class CinemaPage extends StatefulWidget {
  const CinemaPage({super.key, required this.slug, required this.store});

  final String slug;
  final DataStore store;

  @override
  State<CinemaPage> createState() => _CinemaPageState();
}

class _CinemaPageState extends State<CinemaPage> {
  String? _chosen; // day picked in the calendar; null = the first one with shows
  Timer? _minute;

  @override
  void initState() {
    super.initState();
    _minute = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _minute?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final data = widget.store.data!;
        final cinema = data.cinemasBySlug[widget.slug];
        final programme = Programme.build(data, widget.store.now, cinema: widget.slug);
        final byDay = programme.byCinemaDay[widget.slug] ?? {};
        final days = byDay.keys.toList()..sort();
        final selected = days.contains(_chosen) ? _chosen! : (days.isEmpty ? null : days.first);
        // Opened without choosing a day and nothing left today: say these are a later day's
        final todayOver = _chosen == null && selected != null && selected.compareTo(programme.today) > 0;
        final films = selected == null ? <MapEntry<int, Map<String, List<UpcomingShow>>>>[] : byDay[selected]!.entries.toList();
        DateTime firstStart(Map<String, List<UpcomingShow>> bySala) => sortedSalas(bySala).first.value.first.start;
        films.sort((a, b) => firstStart(a.value).compareTo(firstStart(b.value)));
        final coming = comingFilms(programme, ''); // only this cinema's shows and announcements

        final salas = {
          for (final films in byDay.values)
            for (final bySala in films.values)
              for (final sala in bySala.keys)
                if (sala.isNotEmpty) sala,
        }.toList()
          ..sort();
        final about = [if (cinema?.city case final c?) c, if (salas.isNotEmpty) salas.join(', ')].join(' · ');
        const margin = EdgeInsets.symmetric(horizontal: CnvSizes.pageMargin);
        const gap = SizedBox(height: 16);

        return Title(
          title: '${cinema?.name ?? widget.slug} · CNV',
          color: CnvColors.background,
          child: Scaffold(
            appBar: AppBar(title: const Text('Cinema')),
            body: ClapRefresh(
              onRefresh: widget.store.refresh,
              child: ListView(
                padding: EdgeInsets.fromLTRB(0, 8, 0, BottomPadding.of(context, minimum: 24)),
                children: [
                  Padding(
                    padding: margin,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        MarqueeSign(text: cinema?.nameOnly ?? widget.slug),
                        if (about.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(about, style: CnvText.body.copyWith(color: CnvColors.textMuted)),
                        ],
                        if (cinema != null && cinema.url.isNotEmpty) ...[
                          gap,
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(64, 46),
                              foregroundColor: CnvColors.text,
                              side: BorderSide(color: CnvColors.border),
                            ),
                            onPressed: () => openLink(context, cinema.url),
                            icon: const Icon(Icons.open_in_new, size: 18),
                            label: const Text('Sito del cinema'),
                          ),
                        ],
                        NotUpdatedNotice(data: data, cinema: widget.slug),
                      ],
                    ),
                  ),
                  if (days.isEmpty)
                    Padding(
                      padding: EdgeInsets.fromLTRB(CnvSizes.pageMargin, 30, CnvSizes.pageMargin, 0),
                      child: Text('Il sito del cinema non ha spettacoli in programma.',
                          textAlign: TextAlign.center, style: TextStyle(color: CnvColors.textMuted)),
                    )
                  else ...[
                    gap,
                    DayRow(days: days, today: programme.today, selected: selected!, onSelected: (d) => setState(() => _chosen = d)),
                    Padding(
                      padding: margin,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 12),
                          Text('Tocca un orario: si apre la pagina d’acquisto sul sito del cinema.',
                              style: CnvText.secondary),
                          if (todayOver) ...[
                            const SizedBox(height: 12),
                            StatusNote(
                              'Oggi non ci sono altri spettacoli: ecco quelli di ${formatDay(selected, programme.today)}.',
                              tone: NoteTone.warn,
                            ),
                          ],
                          for (final f in films)
                            if (data.filmsById[f.key] case final film?) ...[
                              gap,
                              _CinemaFilmCard(film: film, bySala: f.value, store: widget.store, today: programme.day),
                            ],
                        ],
                      ),
                    ),
                  ],
                  if (coming.isNotEmpty)
                    Padding(
                      padding: margin,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SectionTitle('In arrivo qui', margin: EdgeInsets.only(top: 28, bottom: 8)),
                          Text('I film che questo cinema proietterà o annuncia.', style: CnvText.secondary),
                          const SizedBox(height: 12),
                          for (final c in coming) ComingCard(coming: c, today: programme.today, store: widget.store),
                        ],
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
}

/// A film of the chosen day in a cinema's page: poster, title, data and votes, then its shows.
class _CinemaFilmCard extends StatelessWidget {
  const _CinemaFilmCard({required this.film, required this.bySala, required this.store, required this.today});

  final Film film;
  final Map<String, List<UpcomingShow>> bySala;
  final DataStore store;
  final String today;

  void _open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => FilmPage(film: film, store: store)));

  @override
  Widget build(BuildContext context) {
    return CnvCard(
      gap: 14,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              button: true,
              label: 'Apri la scheda del film',
              child: GestureDetector(onTap: () => _open(context), child: Poster(url: film.poster, width: 74)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: () => _open(context),
                    child: Text(film.title.toUpperCase(), semanticsLabel: film.title, style: CnvText.section),
                  ),
                  const SizedBox(height: 5),
                  FilmMeta(film: film),
                  const SizedBox(height: 10),
                  VoteButtons(film: film, data: store.data!, today: today, hidden: store.myCinemas.hidden, look: VoteLook.squares),
                ],
              ),
            ),
          ],
        ),
        TimePills(bySala: bySala),
      ],
    );
  }
}

/// "Cinema Unical · Rende", that opens the cinema's page.
class CinemaName extends StatelessWidget {
  const CinemaName({
    super.key,
    required this.cinema,
    required this.slug,
    required this.store,
    this.small = false,
    this.note,
  });

  final Cinema? cinema;
  final String slug;
  final DataStore store;
  final bool small;
  final String? note; // in place of the city

  @override
  Widget build(BuildContext context) {
    final city = cinema?.city;
    return InkWell(
      onTap: () => openCinema(context, slug, store),
      child: Padding(
        padding: small ? const EdgeInsets.symmetric(vertical: 5) : const EdgeInsets.only(top: 8, bottom: 10),
        child: Text.rich(
          TextSpan(children: [
            TextSpan(
              text: cinema?.nameOnly ?? slug,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: CnvColors.text,
                decoration: TextDecoration.underline,
                decorationColor: CnvColors.textMuted,
              ),
            ),
            if (note ?? city case final t?) TextSpan(text: ' · $t', style: TextStyle(color: CnvColors.textMuted)),
          ]),
          style: small ? CnvText.secondary : CnvText.body,
        ),
      ),
    );
  }
}

/// The choice of the cinema: a touch on a name marks it, "Mostra gli spettacoli" returns its slug
/// ('' for all of them; null when closed without choosing), the arrow opens the cinema's page.
Future<String?> chooseCinema(BuildContext context, DataStore store, {String? current}) async {
  final choice = await showSpringBottomSheet<(String, bool)>(
    context: context,
    builder: (sheet) => _CinemaSheet(store: store, current: current ?? ''),
  );
  if (choice == null) return null;
  final (slug, open) = choice;
  if (!open) return slug;
  if (context.mounted) openCinema(context, slug, store);
  return null;
}

class _CinemaSheet extends StatefulWidget {
  const _CinemaSheet({required this.store, required this.current});

  final DataStore store;
  final String current; // '' = all of them

  @override
  State<_CinemaSheet> createState() => _CinemaSheetState();
}

class _CinemaSheetState extends State<_CinemaSheet> {
  late String _marked = widget.current;

  @override
  Widget build(BuildContext context) {
    final data = widget.store.mine!;
    final programme = Programme.build(data, widget.store.now);
    String? todayLine(Cinema c) {
      final n = programme.byCinemaDay[c.slug]?[programme.today]?.length ?? 0;
      return [if (c.city case final city?) city, if (n > 0) '$n film ancora oggi'].join(' · ');
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(CnvSizes.pageMargin, 20, CnvSizes.pageMargin, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('CINEMA', semanticsLabel: 'Cinema', style: CnvText.filmTitle),
            const SizedBox(height: 10),
            Text('Scegli quali spettacoli vedere. Con › apri la pagina del cinema.',
                style: CnvText.body.copyWith(color: CnvColors.textMuted)),
            const SizedBox(height: 8),
            _CinemaChoice(
              name: 'Tutti i cinema',
              detail: '${data.cinemas.length} cinema',
              selected: _marked.isEmpty,
              onChoose: () => setState(() => _marked = ''),
            ),
            for (final c in data.cinemas) ...[
              const Divider(height: 1),
              _CinemaChoice(
                name: c.nameOnly,
                detail: todayLine(c),
                selected: _marked == c.slug,
                onChoose: () => setState(() => _marked = c.slug),
                onOpen: () => Navigator.of(context).pop((c.slug, true)),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(context).pop((_marked, false)),
              child: const Text('Mostra gli spettacoli'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CinemaChoice extends StatelessWidget {
  const _CinemaChoice({required this.name, required this.selected, required this.onChoose, this.detail, this.onOpen});

  final String name;
  final String? detail;
  final bool selected;
  final VoidCallback onChoose;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Semantics(
            selected: selected,
            inMutuallyExclusiveGroup: true,
            child: InkWell(
              onTap: onChoose,
              borderRadius: BorderRadius.circular(10),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 60),
                child: Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: selected ? CnvColors.accent : CnvColors.textMuted, width: 2),
                      ),
                      alignment: Alignment.center,
                      child: selected
                          ? Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(color: CnvColors.accent, shape: BoxShape.circle),
                            )
                          : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name, style: CnvText.body.copyWith(fontWeight: FontWeight.w600)),
                            if (detail case final d? when d.isNotEmpty) Text(d, style: CnvText.secondary),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (onOpen != null) ...[
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Pagina di $name',
            style: IconButton.styleFrom(
              backgroundColor: CnvColors.surface2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              fixedSize: const Size(CnvSizes.touchTarget, CnvSizes.touchTarget),
            ),
            icon: const Icon(Icons.chevron_right),
            onPressed: onOpen,
          ),
        ],
      ],
    );
  }
}
