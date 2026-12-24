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
import '../widgets/spring_sheet.dart';
import '../widgets/wide.dart';
import 'film_page.dart';

/// "Visti": films marked ✓, with day and cinema to correct, the statistics, and the file
/// for the Letterboxd diary.
class VistiPage extends StatelessWidget {
  const VistiPage({super.key, required this.store, this.scroll});

  final DataStore store;
  final ScrollController? scroll; // to go back to the top (tap on the open tab)

  @override
  Widget build(BuildContext context) {
    final data = store.data!;
    final personal = PersonalScope.of(context);
    final today = programmeDay(store.now);
    final films = seenFilms(data, personal);
    final ready = toDiary(data, personal);
    final missing = [for (final f in films) if (!personal.diary.containsKey(f.id) && f.tmdbId == null) f];

    final title = Semantics(
      header: true,
      child: Text('VISTI', semanticsLabel: 'Visti', style: CnvText.pageTitle),
    );
    const nothing = EmptyPage(
      text: 'Nessun film visto per ora.',
      detail: 'Quando vedi un film al cinema, segnalo con l’occhio.',
    );
    final intro = Text(
      'I film che hai visto, con giorno e cinema. Da qui vanno nel diario di Letterboxd.',
      style: CnvText.body.copyWith(color: CnvColors.textMuted),
    );
    final steps = ExportSteps(
      count: ready.length,
      label: 'film per il diario',
      note: 'con il giorno in cui li hai visti',
      downloadLabel: 'Scarica CSV per il diario',
      importNote: 'Impostazioni → Importa ed esporta → Importa i tuoi dati.',
      doneTitle: 'Segnali come importati',
      onDownload: () => shareTextFile(context, 'letterboxd_diario_$today.csv', diaryCsv(ready, personal.seen), 'text/csv'),
      onImported: () async {
        if (await confirmImported(context)) await personal.markDiary([for (final f in ready) f.id], today);
      },
    );
    final listHeader = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        SectionTitle('Elenco', margin: EdgeInsets.zero),
        SizedBox(width: 8),
        Expanded(
          child: Text('giorno e cinema si correggono qui', textAlign: TextAlign.right, style: CnvText.secondary),
        ),
      ],
    );

    if (isWide(context) && films.isEmpty) {
      return ClapRefresh(
        onRefresh: store.refresh,
        child: WidePage(controller: scroll, children: [title, const SizedBox(height: 6), nothing]),
      );
    }
    // On a PC: title and statistics on the left, the diary and the films on the right
    if (isWide(context)) {
      return ClapRefresh(
        onRefresh: store.refresh,
        child: WideColumns(
          controller: scroll,
          sideWidth: null,
          side: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [title, const SizedBox(height: 6), intro]),
            SeenStatsView(stats: SeenStats.of(films, personal.seen, data, today), films: films),
          ],
          main: [
            if (ready.isNotEmpty) steps,
            if (missing.isNotEmpty) MissingTmdbNotice(films: missing),
            listHeader,
            for (final f in films) _SeenCard(film: f, store: store, today: today),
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
          if (films.isEmpty)
            nothing
          else ...[
            intro,
            const SizedBox(height: 16),
            SeenStatsView(stats: SeenStats.of(films, personal.seen, data, today), films: films),
            const SizedBox(height: 16),
            if (ready.isNotEmpty) ...[steps, const SizedBox(height: 16)],
            if (missing.isNotEmpty) MissingTmdbNotice(films: missing),
            const SizedBox(height: 6),
            listHeader,
            const SizedBox(height: 16),
            for (final f in films)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _SeenCard(film: f, store: store, today: today),
              ),
          ],
        ],
      ),
    );
  }
}

/// The cinema as it is called in short, e.g. "Garden" for "Cinema Garden (Rende)".
String _shortCinema(String name) =>
    name.replaceFirst(RegExp(r'^Cinema '), '').replaceFirst(RegExp(r'\s*\([^()]+\)$'), '');

/// A seen film: poster, title, day and cinema to correct, and where it stands with Letterboxd.
class _SeenCard extends StatelessWidget {
  const _SeenCard({required this.film, required this.store, required this.today});

  final Film film;
  final DataStore store;
  final String today;

  void _open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => FilmPage(film: film, store: store)));

  Future<void> _pickDate(BuildContext context, PersonalStore personal, String? current) async {
    final last = parseDay(today);
    final initial = current != null ? parseDay(current) : last;
    final oldest = DateTime(2000);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(last) ? last : initial,
      firstDate: initial.isBefore(oldest) ? initial : oldest, // a restored copy may have older days
      lastDate: last,
      helpText: "Quando l'hai visto?",
    );
    if (picked != null) await personal.setSeen(film.id, date: isoDate(picked));
  }

  Future<void> _pickCinema(BuildContext context, PersonalStore personal, String? current) async {
    final data = store.data!;
    // A cinema no longer followed still shows in the list
    final hidden = store.myCinemas.hidden; // the cinemas not followed come last
    final cinemas = {
      for (final off in const [false, true])
        for (final c in data.cinemas)
          if (hidden.contains(c.slug) == off) c.slug: c.name,
    };
    if (current != null) cinemas.putIfAbsent(current, () => current);
    final choice = await showSpringBottomSheet<String>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text("Dove l'hai visto?", style: CnvText.section),
            ),
            for (final e in cinemas.entries)
              ListTile(
                leading: const Icon(Icons.theaters),
                title: Text(e.value),
                trailing: e.key == current ? Icon(Icons.check, color: CnvColors.accent) : null,
                onTap: () => Navigator.of(sheet).pop(e.key),
              ),
            ListTile(
              leading: Icon(Icons.close, color: CnvColors.textMuted),
              title: Text('Non indicato', style: TextStyle(color: CnvColors.textMuted)),
              onTap: () => Navigator.of(sheet).pop(''),
            ),
          ],
        ),
      ),
    );
    if (choice == null) return; // closed without choosing
    await personal.setSeen(film.id, cinema: choice.isEmpty ? null : choice, clearCinema: choice.isEmpty);
  }

  @override
  Widget build(BuildContext context) {
    final personal = PersonalScope.of(context);
    final info = personal.seen[film.id];
    final inDiary = personal.diary.containsKey(film.id);
    final cinema = info?.cinema;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CnvColors.surface,
        borderRadius: BorderRadius.circular(CnvSizes.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(onTap: () => _open(context), child: Poster(url: film.poster, width: 64)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: () => _open(context),
                      child: Text(film.title.toUpperCase(), semanticsLabel: film.title, style: CnvText.section),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _PillButton(
                          icon: Icons.calendar_today_outlined,
                          label: info?.date != null ? longDate(info!.date!, today) : 'Giorno?',
                          onTap: () => _pickDate(context, personal, info?.date),
                        ),
                        _PillButton(
                          icon: Icons.place_outlined,
                          label: cinema != null
                              ? _shortCinema(store.data!.cinemasBySlug[cinema]?.name ?? cinema)
                              : 'Cinema?',
                          onTap: () => _pickCinema(context, personal, cinema),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: inDiary
                      ? CnvColors.textMuted
                      : film.tmdbId != null
                          ? CnvColors.accent
                          : CnvColors.yellow,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  inDiary
                      ? 'Nel diario di Letterboxd'
                      : film.tmdbId != null
                          ? 'Nel prossimo file per il diario'
                          : 'Senza abbinamento TMDB',
                  style: CnvText.secondary,
                ),
              ),
              if (inDiary)
                TextButton(onPressed: () => personal.diaryAgain(film.id), child: const Text('Esporta di nuovo')),
            ],
          ),
        ],
      ),
    );
  }
}

/// A round button with an icon, for the day and the cinema.
class _PillButton extends StatelessWidget {
  const _PillButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, CnvSizes.touchTarget),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        foregroundColor: CnvColors.text,
        side: BorderSide(color: CnvColors.border),
        shape: const StadiumBorder(),
      ),
      onPressed: onTap,
      icon: Icon(icon, size: 16),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)),
    );
  }
}

/// The numbers of the films seen, and bars by month, cinema and genre.
class SeenStatsView extends StatelessWidget {
  const SeenStatsView({super.key, required this.stats, required this.films});

  final SeenStats stats;
  final List<Film> films; // the latest first

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Panel(
          children: [
            CinemaSeats(films: [for (final f in films.reversed) f.title]),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _Number('${stats.total}', 'film visti')),
                const SizedBox(width: 12),
                Expanded(child: _Number('${stats.thisMonth}', 'questo mese')),
                if (stats.topCinema case final c?) ...[
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: _Number(_shortCinema(c), 'cinema più frequentato')),
                ],
              ],
            ),
            if (stats.topGenre case final g?) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Text('Genere più visto', style: CnvText.secondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      g,
                      textAlign: TextAlign.right,
                      style: CnvText.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        _Panel(
          children: [
            Text('Statistiche', style: CnvText.body.copyWith(fontWeight: FontWeight.w600)),
            _Bars(title: 'Per mese', rows: stats.byMonth),
            _Bars(title: 'Per cinema', rows: [for (final (name, n) in stats.byCinema) (_shortCinema(name), n)]),
            _Bars(title: 'Per genere', rows: stats.byGenre),
          ],
        ),
      ],
    );
  }
}

/// The hall of the films seen: the screen, and a seat taken for each film, from the first one. A tap on
/// a seat says which film it is. A new row is added when the last one is full.
class CinemaSeats extends StatelessWidget {
  const CinemaSeats({super.key, required this.films});

  final List<String> films; // the titles, the first film seen first

  static const perRow = 10;

  @override
  Widget build(BuildContext context) {
    final rows = films.length ~/ perRow + 1;
    // The list under it has the same films with their names: nothing more for a screen reader
    return ExcludeSemantics(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            children: [
              FractionallySizedBox(
                widthFactor: 0.8,
                child: Container(
                  height: 5,
                  margin: const EdgeInsets.only(top: 2, bottom: 18),
                  decoration: ShapeDecoration(
                    color: CnvColors.text,
                    shape: const OvalBorder(),
                    shadows: [
                      BoxShadow(color: CnvColors.text.withValues(alpha: 0.45), blurRadius: 18, offset: const Offset(0, 7)),
                    ],
                  ),
                ),
              ),
              for (var row = 0; row < rows; row++)
                Row(
                  children: [
                    for (var i = row * perRow; i < (row + 1) * perRow; i++)
                      Expanded(
                        child: i < films.length
                            ? Tooltip(
                                message: films[i],
                                triggerMode: TooltipTriggerMode.tap,
                                child: _Seat(taken: true, latest: i == films.length - 1),
                              )
                            : const _Seat(),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A seat of the hall, green when taken. The one of the [latest] film lights up when the page opens.
class _Seat extends StatelessWidget {
  const _Seat({this.taken = false, this.latest = false});

  final bool taken;
  final bool latest;

  static const _shape = BorderRadius.vertical(top: Radius.circular(7), bottom: Radius.circular(3));

  @override
  Widget build(BuildContext context) {
    final start = latest && !MediaQuery.disableAnimationsOf(context) ? 0.0 : 1.0;
    return ColoredBox(
      color: Colors.transparent, // also the space around it can be tapped
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3.5),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: start, end: 1),
          duration: const Duration(milliseconds: 900),
          curve: const Interval(0.5, 1),
          builder: (context, t, _) {
            final light = taken ? t : 0.0;
            final edge = Color.lerp(CnvColors.border, Color.lerp(CnvColors.green, Colors.black, 0.4), light)!;
            return Container(
              height: 20,
              padding: const EdgeInsets.only(bottom: 4),
              decoration: BoxDecoration(color: edge, borderRadius: _shape),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Color.lerp(CnvColors.surface2, CnvColors.green, light),
                  borderRadius: _shape,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CnvColors.surface,
        borderRadius: BorderRadius.circular(CnvSizes.cardRadius),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

class _Number extends StatelessWidget {
  const _Number(this.value, this.caption);

  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 32,
          // A long cinema name gets smaller instead of being cut
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.bottomLeft,
            child: Text(value.toUpperCase(), semanticsLabel: value, style: CnvText.filmTitle),
          ),
        ),
        const SizedBox(height: 4),
        Text(caption, style: CnvText.small),
      ],
    );
  }
}

class _Bars extends StatelessWidget {
  const _Bars({required this.title, required this.rows});

  final String title;
  final List<(String, int)> rows;

  @override
  Widget build(BuildContext context) {
    final max = rows.fold(1, (m, r) => r.$2 > m ? r.$2 : m);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: CnvText.body.copyWith(fontWeight: FontWeight.w600)),
          for (final (label, n) in rows)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 100,
                    child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: CnvText.secondary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: LinearProgressIndicator(
                      value: n / max,
                      minHeight: 10,
                      borderRadius: BorderRadius.circular(5),
                      backgroundColor: CnvColors.surface2,
                      color: CnvColors.accent,
                    ),
                  ),
                  SizedBox(
                    width: 30,
                    child: Text('$n', textAlign: TextAlign.right, style: CnvText.secondary.copyWith(color: CnvColors.text)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
