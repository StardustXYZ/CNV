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
import '../widgets/spring_sheet.dart';
import 'film_page.dart';
import '../l10n/tr.dart';

/// The films seen (marked ✓), for Profilo: the hall with the statistics, the list with day and cinema to
/// correct and, at the end, the file for the Letterboxd diary.
List<Widget> seenParts(
  BuildContext context,
  DataStore store, {
  required Key exportKey,
  required VoidCallback onExport,
}) {
  final data = store.data!;
  final personal = PersonalScope.of(context);
  final today = programmeDay(store.now);
  final films = seenFilms(data, personal);
  if (films.isEmpty) return [EmptyPage(text: tr.noneSeen, detail: tr.noneSeenText)];
  final ready = toDiary(data, personal);
  final missing = [for (final f in films) if (!personal.diary.containsKey(f.id) && f.tmdbId == null) f];
  return [
    SeenStatsView(stats: SeenStats.of(films, personal.seen, data, today), films: films),
    const SizedBox(height: 16),
    ListHeader(title: tr.list, toExport: ready.length, onExport: onExport),
    const SizedBox(height: 10),
    for (final (i, f) in films.indexed)
      CardRow(key: ValueKey(f.id), index: i, count: films.length, child: _SeenRow(film: f, store: store, today: today)),
    const SizedBox(height: 16),
    if (missing.isNotEmpty) MissingTmdbNotice(films: missing),
    if (ready.isNotEmpty)
      ExportBox(
        key: exportKey,
        title: tr.forDiary(ready.length),
        how: tr.diaryHow,
        site: 'https://letterboxd.com/import/',
        onDownload: () => shareTextFile(context, 'letterboxd_diario_$today.csv', diaryCsv(ready, personal.seen), 'text/csv'),
        onImported: () async {
          if (await confirmImported(context)) await personal.markDiary([for (final f in ready) f.id], today);
        },
      ),
  ];
}

/// The cinema as it is called in short, e.g. "Garden" for "Cinema Garden (Rende)".
String _shortCinema(String name) =>
    name.replaceFirst(RegExp(r'^Cinema '), '').replaceFirst(RegExp(r'\s*\([^()]+\)$'), '');

/// A seen film: poster, title, day and cinema to correct, and whether Letterboxd has it already.
class _SeenRow extends StatelessWidget {
  const _SeenRow({required this.film, required this.store, required this.today});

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
      helpText: tr.whenSeen,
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
              child: Text(tr.whereSeen, style: CnvText.section),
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
              title: Text(tr.notGiven, style: TextStyle(color: CnvColors.textMuted)),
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
    return Row(
      children: [
        GestureDetector(onTap: () => _open(context), child: Poster(url: film.poster, width: 55)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: () => _open(context),
                child: Text(film.title.toUpperCase(), semanticsLabel: film.title, style: CnvText.section),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                children: [
                  _PillButton(
                    icon: Icons.calendar_today_outlined,
                    label: info?.date != null ? shortDate(info!.date!, today) : tr.dayAsk,
                    onTap: () => _pickDate(context, personal, info?.date),
                  ),
                  _PillButton(
                    icon: Icons.place_outlined,
                    label: cinema != null ? _shortCinema(store.data!.cinemasBySlug[cinema]?.name ?? cinema) : tr.cinemaAsk,
                    onTap: () => _pickCinema(context, personal, cinema),
                  ),
                ],
              ),
              if (inDiary)
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Text(tr.inDiary, style: CnvText.small),
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, CnvSizes.touchTarget),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      onPressed: () => personal.diaryAgain(film.id),
                      child: Text(tr.exportAgain),
                    ),
                  ],
                )
              else if (film.tmdbId == null)
                Text(tr.noTmdb, style: CnvText.small.copyWith(color: CnvColors.yellow)),
            ],
          ),
        ),
      ],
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
        minimumSize: const Size(0, 36), // the touch area around it stays 48
        tapTargetSize: MaterialTapTargetSize.padded,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        foregroundColor: CnvColors.text,
        side: BorderSide(color: CnvColors.border),
        shape: const StadiumBorder(),
      ),
      onPressed: onTap,
      icon: Icon(icon, size: 14),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
    );
  }
}

/// The numbers of the films seen and, when opened, the bars by month, cinema and genre.
class SeenStatsView extends StatefulWidget {
  const SeenStatsView({super.key, required this.stats, required this.films});

  final SeenStats stats;
  final List<Film> films; // the latest first

  @override
  State<SeenStatsView> createState() => _SeenStatsViewState();
}

class _SeenStatsViewState extends State<SeenStatsView> with AutomaticKeepAliveClientMixin {
  bool _open = false;

  @override
  bool get wantKeepAlive => true; // scrolled away and back: still open, and the seat does not light up again

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final stats = widget.stats, films = widget.films;
    return _Panel(
      children: [
          CinemaSeats(films: [for (final f in films.reversed) f.title]),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _Number('${stats.total}', tr.filmsSeen)),
              const SizedBox(width: 12),
              Expanded(child: _Number('${stats.thisMonth}', tr.thisMonth)),
              if (stats.topCinema case final c?) ...[
                const SizedBox(width: 12),
                Expanded(flex: 2, child: _Number(_shortCinema(c), tr.topCinema)),
              ],
            ],
          ),
          if (stats.topGenre case final g?) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Text(tr.topGenre, style: CnvText.secondary),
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
        const SizedBox(height: 10),
        Divider(height: 1, color: CnvColors.border),
        Semantics(
          button: true,
          expanded: _open,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Expanded(
                    child: Text(tr.allStatistics, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  ),
                  Icon(_open ? Icons.expand_less : Icons.expand_more, size: 20),
                ],
              ),
            ),
          ),
        ),
        if (_open) ...[
          _Bars(title: tr.perMonth, rows: stats.byMonth),
          _Bars(title: tr.perCinema, rows: [for (final (name, n) in stats.byCinema) (_shortCinema(name), n)]),
          _Bars(title: tr.perGenre, rows: stats.byGenre),
        ],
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
