import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../data/programme.dart';
import '../data/repository.dart';
import '../data/schedule.dart';
import '../theme.dart';
import '../widgets/cinema_motion.dart';
import '../widgets/film_widgets.dart';
import '../widgets/page_parts.dart';
import '../widgets/vote_buttons.dart';
import '../widgets/wide.dart';
import 'cinema_page.dart';
import 'film_page.dart';
import 'in_sala_page.dart' show titleMatches;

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

void _openFilm(BuildContext context, Film film, DataStore store) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => FilmPage(film: film, store: store)));

/// "In uscita": the announced films, as a list grouped by date or as a month calendar.
class InUscitaPage extends StatefulWidget {
  const InUscitaPage({super.key, required this.store, this.scroll});

  final DataStore store;
  final ScrollController? scroll; // to go back to the top (tap on the open tab)

  @override
  State<InUscitaPage> createState() => _InUscitaPageState();
}

class _InUscitaPageState extends State<InUscitaPage> {
  final _search = TextEditingController();
  bool _calendar = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final programme = Programme.build(widget.store.mine!, widget.store.now);
    final all = comingFilms(programme, '');
    final title = Semantics(
      header: true,
      child: Text('IN USCITA', semanticsLabel: 'In uscita', style: CnvText.pageTitle),
    );
    // On a PC both views together: the calendar on the left, the list by date on the right
    if (isWide(context) && all.isNotEmpty) {
      return ClapRefresh(
        onRefresh: widget.store.refresh,
        child: WideColumns(
          controller: widget.scroll,
          sideWidth: null,
          side: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title,
                const SizedBox(height: 6),
                Text('I film annunciati dai cinema', style: CnvText.body.copyWith(color: CnvColors.textMuted)),
              ],
            ),
            TitleSearchBar(controller: _search, onChanged: () => setState(() {})),
            _MonthCalendar(films: all, today: programme.today, store: widget.store),
          ],
          main: _list(comingFilms(programme, _search.text), programme.today),
        ),
      );
    }
    return ClapRefresh(
      onRefresh: widget.store.refresh,
      child: ListView(
        controller: widget.scroll,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(CnvSizes.pageMargin, 8, CnvSizes.pageMargin, 24),
        children: [
          title,
          const SizedBox(height: 6),
          if (all.isEmpty)
            const EmptyPage(text: 'Nessun film in uscita al momento.')
          else ...[
            Text('I film annunciati dai cinema', style: CnvText.body.copyWith(color: CnvColors.textMuted)),
            const SizedBox(height: 16),
            _ViewChoice(calendar: _calendar, onChanged: (c) => setState(() => _calendar = c)),
            const SizedBox(height: 16),
            if (_calendar)
              _MonthCalendar(films: all, today: programme.today, store: widget.store)
            else ...[
              TitleSearchBar(controller: _search, onChanged: () => setState(() {})),
              const SizedBox(height: 16),
              ..._list(comingFilms(programme, _search.text), programme.today),
            ],
          ],
        ],
      ),
    );
  }

  List<Widget> _list(List<ComingFilm> films, String today) {
    if (films.isEmpty) {
      return const [EmptyPage(text: 'Nessun film in uscita con questo titolo.')];
    }
    final byDate = <String, List<ComingFilm>>{}; // in order, as the films
    final undated = <ComingFilm>[];
    for (final c in films) {
      (c.first == null ? undated : byDate.putIfAbsent(c.first!, () => [])).add(c);
    }
    return [
      for (final e in byDate.entries)
        _DateGroup(key: ValueKey(e.key), date: e.key, films: e.value, today: today, store: widget.store),
      if (undated.isNotEmpty) ...[
        const SizedBox(height: 6),
        const SectionTitle('Data da definire', margin: EdgeInsets.zero),
        const SizedBox(height: 16),
        _UndatedFilms(films: undated, today: today, store: widget.store),
      ],
    ];
  }
}

/// "Elenco" or "Calendario".
class _ViewChoice extends StatelessWidget {
  const _ViewChoice({required this.calendar, required this.onChanged});

  final bool calendar;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: CnvColors.surface,
        borderRadius: BorderRadius.circular(CnvSizes.buttonRadius),
      ),
      child: Row(
        children: [
          for (final (value, label) in const [(false, 'Elenco'), (true, 'Calendario')])
            Expanded(
              child: Semantics(
                button: true,
                selected: calendar == value,
                child: Material(
                  color: calendar == value ? CnvColors.surface2 : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(9),
                    onTap: () => onChanged(value),
                    child: SizedBox(
                      height: CnvSizes.touchTarget,
                      child: Center(
                        child: Text(
                          label,
                          style: CnvText.body.copyWith(
                            fontWeight: FontWeight.w600,
                            color: calendar == value ? CnvColors.text : CnvColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The films that come out on a date: the day and the month on the left, the films on the right.
class _DateGroup extends StatelessWidget {
  const _DateGroup({super.key, required this.date, required this.films, required this.today, required this.store});

  final String date;
  final List<ComingFilm> films;
  final String today;
  final DataStore store;

  @override
  Widget build(BuildContext context) {
    final d = parseDay(date);
    final small = CnvText.small.copyWith(fontWeight: FontWeight.w600, letterSpacing: 1);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 44,
            child: Semantics(
              header: true,
              label: 'Dal ${longDate(date, today)}',
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Column(
                  children: [
                    Text('${d.day}', style: CnvText.filmTitle),
                    Text(shortMonth(d.month).toUpperCase(), style: small),
                    if (d.year != parseDay(today).year) Text('${d.year}', style: small),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Container(
              padding: const EdgeInsets.only(bottom: 18),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: CnvColors.border))),
              child: Column(
                children: [
                  for (final (i, c) in films.indexed) ...[
                    if (i > 0) const SizedBox(height: 16),
                    _ComingRow(coming: c, today: today, store: store),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A film coming out: poster, title, its cinemas (with their date, when it is later) and the votes.
class _ComingRow extends StatelessWidget {
  const _ComingRow({super.key, required this.coming, required this.today, required this.store, this.posterWidth = 60});

  final ComingFilm coming;
  final String today;
  final DataStore store;
  final double posterWidth;

  @override
  Widget build(BuildContext context) {
    final film = coming.film;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          label: 'Apri la scheda del film',
          child: GestureDetector(
            onTap: () => _openFilm(context, film, store),
            child: Poster(url: film.poster, width: posterWidth),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: () => _openFilm(context, film, store),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Flexible(
                      child: Text(film.title.toUpperCase(), semanticsLabel: film.title, style: CnvText.section),
                    ),
                    if (film.event) const Padding(padding: EdgeInsets.only(left: 8), child: EventBadge()),
                  ],
                ),
              ),
              for (final r in coming.releases)
                CinemaName(
                  cinema: store.data!.cinemasBySlug[r.cinema],
                  slug: r.cinema,
                  store: store,
                  small: true,
                  note: r.date == null
                      ? 'data da definire'
                      : (r.date == coming.first ? null : 'dal ${parseDay(r.date!).day}/${parseDay(r.date!).month}'),
                ),
              const SizedBox(height: 4),
              VoteButtons(film: film, data: store.data!, today: today, hidden: store.myCinemas.hidden, look: VoteLook.squares),
            ],
          ),
        ),
      ],
    );
  }
}

/// The films without a date yet, in one box: title, cinemas and votes.
class _UndatedFilms extends StatelessWidget {
  const _UndatedFilms({required this.films, required this.today, required this.store});

  final List<ComingFilm> films;
  final String today;
  final DataStore store;

  @override
  Widget build(BuildContext context) {
    final data = store.data!;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CnvColors.surface,
        borderRadius: BorderRadius.circular(CnvSizes.cardRadius),
      ),
      child: Column(
        children: [
          for (final (i, c) in films.indexed) ...[
            if (i > 0) Divider(height: 29, thickness: 1, color: CnvColors.border),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _openFilm(context, c.film, store),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.film.title, style: CnvText.body.copyWith(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(
                          [for (final r in c.releases) data.cinemasBySlug[r.cinema]?.nameOnly ?? r.cinema].join(', '),
                          style: CnvText.secondary,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 3 * CnvSizes.touchTarget + 2 * 8,
                  child: VoteButtons(film: c.film, data: data, today: today, hidden: store.myCinemas.hidden, look: VoteLook.squares),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

const _monthNames = [
  'Gennaio', 'Febbraio', 'Marzo', 'Aprile', 'Maggio', 'Giugno',
  'Luglio', 'Agosto', 'Settembre', 'Ottobre', 'Novembre', 'Dicembre',
];

/// The month calendar, Monday to Sunday: a dot for each film (up to three) on its first date,
/// and under it the films of the chosen day.
class _MonthCalendar extends StatefulWidget {
  const _MonthCalendar({required this.films, required this.today, required this.store});

  final List<ComingFilm> films;
  final String today;
  final DataStore store;

  @override
  State<_MonthCalendar> createState() => _MonthCalendarState();
}

class _MonthCalendarState extends State<_MonthCalendar> {
  int _shift = 0; // months after the current one
  String? _day; // null, or of another month: the first day with films of this one

  void _move(int months) => setState(() {
        _shift += months;
        _day = null;
      });

  @override
  Widget build(BuildContext context) {
    final today = widget.today;
    final todayDate = parseDay(today);
    final month = DateTime(todayDate.year, todayDate.month + _shift);
    final monthKey = isoDate(month).substring(0, 7);
    final nextKey = isoDate(DateTime(month.year, month.month + 1)).substring(0, 7);
    final byDay = <String, List<ComingFilm>>{}; // in order of date
    for (final c in widget.films) {
      if (c.first != null) byDay.putIfAbsent(c.first!, () => []).add(c);
    }
    final lastMonth = byDay.isEmpty ? monthKey : byDay.keys.last.substring(0, 7);
    final inMonth = [for (final d in byDay.keys) if (d.startsWith(monthKey)) d];
    final selected = inMonth.contains(_day) ? _day : inMonth.firstOrNull;

    // From the Monday on or before the 1st to the Sunday on or after the last day
    final start = DateTime(month.year, month.month, 1 - (month.weekday - 1));
    final end = DateTime(month.year, month.month + 1, 0);
    final days = <DateTime>[];
    for (var d = start; !d.isAfter(end) || days.length % 7 != 0; d = DateTime(d.year, d.month, d.day + 1)) {
      days.add(d);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Mese precedente',
              onPressed: _shift > 0 ? () => _move(-1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                '${_monthNames[month.month - 1]} ${month.year}'.toUpperCase(),
                textAlign: TextAlign.center,
                style: CnvText.number,
              ),
            ),
            IconButton(
              tooltip: 'Mese successivo',
              onPressed: nextKey.compareTo(lastMonth) <= 0 ? () => _move(1) : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ExcludeSemantics(
          child: Row(
            children: [
              for (final name in const ['L', 'M', 'M', 'G', 'V', 'S', 'D'])
                Expanded(
                  child: Text(
                    name,
                    textAlign: TextAlign.center,
                    style: CnvText.small.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
        ),
        for (var week = 0; week < days.length; week += 7)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                for (final (i, d) in days.sublist(week, week + 7).indexed) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: _DayCell(
                      day: d,
                      today: today,
                      inMonth: isoDate(d).startsWith(monthKey),
                      films: isoDate(d).startsWith(monthKey) ? byDay[isoDate(d)]?.length ?? 0 : 0,
                      selected: isoDate(d) == selected,
                      onTap: () => setState(() => _day = isoDate(d)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 22),
        if (selected == null)
          Text(
            'Nessun film in uscita questo mese.',
            textAlign: TextAlign.center,
            style: CnvText.body.copyWith(color: CnvColors.textMuted),
          )
        else ...[
          Row(
            children: [
              Expanded(
                child: SectionTitle(
                  '${capitalize(longWeekday(selected))} ${longDate(selected, today)}',
                  margin: EdgeInsets.zero,
                ),
              ),
              const SizedBox(width: 8),
              Text('${byDay[selected]!.length} film', style: CnvText.secondary),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: CnvColors.surface,
              borderRadius: BorderRadius.circular(CnvSizes.cardRadius),
            ),
            child: Column(
              children: [
                for (final (i, c) in byDay[selected]!.indexed) ...[
                  if (i > 0) const SizedBox(height: 16),
                  _ComingRow(key: ValueKey(c.film.id), coming: c, today: today, store: widget.store, posterWidth: 51),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// A day of the calendar: it can be chosen when some film comes out.
class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.today,
    required this.inMonth,
    required this.films,
    required this.selected,
    required this.onTap,
  });

  final DateTime day;
  final String today;
  final bool inMonth;
  final int films;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final iso = isoDate(day);
    final isToday = iso == today;
    final color = selected ? CnvColors.background : (inMonth ? CnvColors.text : CnvColors.textMuted.withValues(alpha: 0.6));
    return Semantics(
      button: films > 0,
      selected: selected,
      label: '${longDate(iso, today)}${isToday ? ', oggi' : ''}${films > 0 ? ', $films film' : ''}',
      excludeSemantics: true,
      onTap: films > 0 ? onTap : null,
      child: Material(
        color: selected ? CnvColors.accent : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: isToday ? BorderSide(color: CnvColors.text, width: 1.5) : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: films > 0 ? onTap : null,
          child: SizedBox(
            height: 46,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${day.day}',
                  style: CnvText.body.copyWith(
                    fontWeight: selected || isToday ? FontWeight.w700 : FontWeight.w500,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                SizedBox(
                  height: 5,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < films && i < 3; i++)
                        Container(
                          width: 5,
                          height: 5,
                          margin: const EdgeInsets.symmetric(horizontal: 1.5),
                          decoration: BoxDecoration(
                            color: selected ? CnvColors.background : CnvColors.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A film coming out on a cinema's page: poster, title, the date there and the votes.
class ComingCard extends StatelessWidget {
  const ComingCard({super.key, required this.coming, required this.today, required this.store});

  final ComingFilm coming;
  final String today;
  final DataStore store;

  @override
  Widget build(BuildContext context) {
    final film = coming.film;
    return Card(
      color: CnvColors.surface,
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(onTap: () => _openFilm(context, film, store), child: Poster(url: film.poster, width: 64)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: () => _openFilm(context, film, store),
                    child: Text(film.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(height: 3),
                  FilmMeta(film: film),
                  const SizedBox(height: 6),
                  Text(coming.first == null ? 'Data da definire' : 'Dal ${longDate(coming.first!, today)}',
                        style: TextStyle(fontSize: 13, color: CnvColors.accent)),
                  const SizedBox(height: 10),
                  VoteButtons(film: film, data: store.data!, today: today, hidden: store.myCinemas.hidden),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
