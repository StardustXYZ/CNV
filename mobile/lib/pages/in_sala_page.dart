import 'dart:async';

import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../data/personal.dart';
import '../data/programme.dart';
import '../data/repository.dart';
import '../data/schedule.dart';
import '../theme.dart';
import '../widgets/film_widgets.dart';
import '../widgets/vote_buttons.dart';
import 'cinema_page.dart';
import 'film_page.dart';
import 'in_uscita_page.dart' show ComingFilm, comingFilms;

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

/// "In sala": the day chosen among the next ones (today at first) and the films in
/// theaters with their shows. The filters are in the search bar.
class InSalaPage extends StatefulWidget {
  const InSalaPage({super.key, required this.store, this.scroll, this.onOpenComing});

  final DataStore store;
  final ScrollController? scroll; // to go back to the top (tap on the open tab)
  final VoidCallback? onOpenComing; // opens the In uscita page

  @override
  State<InSalaPage> createState() => _InSalaPageState();
}

class _InSalaPageState extends State<InSalaPage> {
  final _search = TextEditingController();
  String? _day; // null: today
  bool _filtersOpen = false;
  String? _genre;
  String? _cinema;
  String? _vote; // null: all; '': not voted yet; 'V' / '?'
  DayPart? _dayPart; // "Orario"
  bool _originalLanguage = false; // "Solo V.O."
  Timer? _minute;

  @override
  void initState() {
    super.initState();
    // Shows that start disappear while the app stays open
    _minute = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _minute?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _clearFilters() => setState(() {
        _search.clear();
        _genre = null;
        _cinema = null;
        _vote = null;
        _dayPart = null;
        _originalLanguage = false;
      });

  bool _voteMatches(String? vote) => _vote == null || (_vote!.isEmpty ? vote == null : vote == _vote);

  @override
  Widget build(BuildContext context) {
    final data = widget.store.data!;
    final personal = PersonalScope.of(context);
    final now = widget.store.now;
    final all = Programme.build(data, now);
    final filter = ShowFilter(dayPart: _dayPart, originalLanguage: _originalLanguage);
    final programme = _cinema == null && !filter.any ? all : Programme.build(data, now, cinema: _cinema, filter: filter);
    final inSala = [for (final f in data.films) if (f.inSala) f];
    final genres = {for (final f in inSala) ?f.genre}.toList()..sort();
    if (!genres.contains(_genre)) _genre = null;

    final days = all.days;
    final day = days.contains(_day) ? _day! : all.day;
    final isToday = day == all.day;

    final films = [
      for (final f in inSala)
        if ((_genre == null || f.genre == _genre) && _voteMatches(personal.vote(f.id)) && titleMatches(f, _search.text)) f,
    ];
    // Today: also the films back on one of the next days, after the others
    bool later(Film f) => isToday && programme.showsOn(f, day) == null;
    final showing = [
      for (final f in films)
        if (isToday ? programme.hasShows(f) : programme.showsOn(f, day) != null) f,
    ]..sort((a, b) {
        if (later(a) != later(b)) return later(a) ? 1 : -1;
        final bySince = (b.since ?? '').compareTo(a.since ?? ''); // latest arrivals first
        return bySince != 0 ? bySince : a.title.compareTo(b.title);
      });
    final narrowed = _genre != null || _cinema != null || _vote != null || filter.any;
    final filtered = _search.text.trim().isNotEmpty || narrowed;
    // With a cinema, the shows or a day chosen, films without them are simply left out
    final gone = _cinema != null || filter.any || !isToday
        ? <Film>[]
        : ([for (final f in films) if (!all.hasShows(f)) f]..sort((a, b) => a.title.compareTo(b.title)));

    final nothing = !filtered && showing.isEmpty; // no film at all
    final coming = filtered ? null : comingFilms(all, '').where((c) => c.first != null).firstOrNull;

    return RefreshIndicator(
      onRefresh: widget.store.refresh,
      child: ListView(
        controller: widget.scroll,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.only(top: 8, bottom: 24),
        children: [
          // One child, so that the search field keeps its place (and the keyboard) below it
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Block(child: _PageHeading(day: day, programme: all, inSala: inSala)),
              if (!_filtersOpen && days.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: _gap),
                  child: _DayRow(
                    days: days,
                    today: all.day,
                    selected: day,
                    onSelected: (d) => setState(() => _day = d),
                  ),
                ),
            ],
          ),
          _Block(
            child: _SearchBar(
              controller: _search,
              filtersOn: narrowed,
              filtersOpen: _filtersOpen,
              onChanged: () => setState(() {}),
              onFilters: () {
                FocusScope.of(context).unfocus();
                setState(() => _filtersOpen = !_filtersOpen);
              },
            ),
          ),
          if (_filtersOpen)
            _Block(child: _filters(context, data, genres, showing.length))
          else ...[
            _Block(gap: 0, child: NotUpdatedNotice(data: data, cinema: _cinema)),
            if (filtered && showing.isEmpty)
              _Block(child: _NoResults(onClear: _clearFilters))
            else if (nothing)
              const _NothingInSala()
            else if (filtered)
              _Block(
                gap: 8,
                child: Row(
                  children: [
                    Expanded(child: Text('${showing.length} film', style: CnvText.secondary)),
                    TextButton(onPressed: _clearFilters, child: const Text('Togli filtri')),
                  ],
                ),
              )
            else
              const _Block(top: 6, child: SectionTitle('Tutti i film', margin: EdgeInsets.zero)),
            for (final f in showing)
              _Block(
                key: ValueKey(f.id),
                child: FilmCard(film: f, programme: programme, store: widget.store, day: isToday ? null : day),
              ),
            if (coming != null) _Block(child: _ComingRow(coming: coming, onTap: widget.onOpenComing)),
            if (gone.isNotEmpty)
              _Block(child: _GoneSection(films: gone, data: data, today: programme.day, store: widget.store)),
          ],
        ],
      ),
    );
  }

  Widget _filters(BuildContext context, CnvData data, List<String> genres, int count) {
    Widget chips<T>(List<(T, String)> options, T current, ValueChanged<T> choose) => Wrap(
          spacing: 8,
          children: [
            for (final (value, label) in options)
              _FilterChoice(label: label, selected: current == value, onTap: () => setState(() => choose(value))),
          ],
        );
    return Material(
      color: CnvColors.surface,
      borderRadius: BorderRadius.circular(CnvSizes.cardRadius),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(child: Text('Filtri', style: TextStyle(fontWeight: FontWeight.w600))),
                TextButton(onPressed: _clearFilters, child: const Text('Togli filtri')),
              ],
            ),
            const SizedBox(height: 8),
            const Text('Voto', style: CnvText.secondary),
            const SizedBox(height: 4),
            chips<String?>(
              const [(null, 'Tutti'), ('', 'Da votare'), ('V', 'V'), ('?', '?')],
              _vote,
              (v) => _vote = v,
            ),
            const SizedBox(height: 8),
            const Text('Orario', style: CnvText.secondary),
            const SizedBox(height: 4),
            chips<DayPart?>(
              [(null, 'A qualsiasi ora'), for (final p in DayPart.values) (p, p.label)],
              _dayPart,
              (p) => _dayPart = p,
            ),
            const SizedBox(height: 8),
            _FilterButton(
              name: 'Cinema',
              value: data.cinemasBySlug[_cinema]?.name ?? 'Tutti i cinema',
              onTap: () async {
                final slug = await chooseCinema(context, widget.store, current: _cinema);
                if (slug != null && mounted) setState(() => _cinema = slug.isEmpty ? null : slug);
              },
            ),
            const SizedBox(height: 12),
            _FilterMenu(
              name: 'Genere',
              value: _genre,
              all: 'Tutti i generi',
              options: genres,
              onChanged: (v) => setState(() => _genre = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Solo V.O.', style: CnvText.body),
              value: _originalLanguage,
              onChanged: (on) => setState(() => _originalLanguage = on),
            ),
            const SizedBox(height: 4),
            FilledButton(
              onPressed: () => setState(() => _filtersOpen = false),
              child: Text('Mostra $count film'),
            ),
          ],
        ),
      ),
    );
  }
}

const _side = 20.0; // the page's side margins
const _gap = 16.0; // between one part of the page and the next

/// A part of the page, with its margins.
class _Block extends StatelessWidget {
  const _Block({super.key, required this.child, this.top = 0, this.gap = _gap});

  final Widget child;
  final double top;
  final double gap;

  @override
  Widget build(BuildContext context) => Padding(padding: EdgeInsets.fromLTRB(_side, top, _side, gap), child: child);
}

/// "OGGI IN SALA", and under it the date with how many films and cinemas.
class _PageHeading extends StatelessWidget {
  const _PageHeading({required this.day, required this.programme, required this.inSala});

  final String day;
  final Programme programme;
  final List<Film> inSala;

  @override
  Widget build(BuildContext context) {
    final today = programme.day;
    final when = day == today ? 'Oggi' : (day == addDays(today, 1) ? 'Domani' : capitalize(longWeekday(day)));
    final shows = [for (final f in inSala) ?programme.showsOn(f, day)];
    final cinemas = {for (final s in shows) ...s.byCinema.keys};
    final count = shows.isEmpty
        ? (day == today ? 'nessun altro spettacolo oggi' : 'nessuno spettacolo')
        : '${shows.length} film in ${cinemas.length} cinema';
    final title = '$when in sala';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(title.toUpperCase(), semanticsLabel: title, style: CnvText.pageTitle),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${capitalize(longWeekday(day))} ${longDate(day, today)} · $count',
          style: CnvText.body.copyWith(color: CnvColors.textMuted),
        ),
      ],
    );
  }
}

/// The next days with shows, to choose from. Five fit on the screen, the others scroll.
class _DayRow extends StatelessWidget {
  const _DayRow({required this.days, required this.today, required this.selected, required this.onSelected});

  final List<String> days;
  final String today;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    const space = 6.0;
    return LayoutBuilder(
      builder: (context, box) {
        // A bit of the sixth shows that there are more
        final fit = days.length > 5 ? 5.3 : 5.0;
        final width = (box.maxWidth - 2 * _side - 4 * space) / fit;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: _side),
          child: Row(
            children: [
              for (final d in days) ...[
                if (d != days.first) const SizedBox(width: space),
                _day(d, width),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _day(String d, double width) {
    final on = d == selected;
    final color = on ? CnvColors.background : CnvColors.text;
    return Semantics(
      button: true,
      selected: on,
      label: d == today ? 'Oggi' : '${capitalize(longWeekday(d))} ${longDate(d, today)}',
      excludeSemantics: true,
      onTap: () => onSelected(d),
      child: Material(
        color: on ? CnvColors.text : CnvColors.surface,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => onSelected(d),
          child: SizedBox(
            width: width,
            height: 56,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  d == today ? 'Oggi' : capitalize(shortWeekday(d)),
                  style: CnvText.small.copyWith(fontWeight: FontWeight.w600, color: color),
                ),
                const SizedBox(height: 2),
                Text('${parseDay(d).day}', style: CnvText.dayNumber.copyWith(color: color)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The search by title, with the button of the filters.
class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.filtersOn,
    required this.filtersOpen,
    required this.onChanged,
    required this.onFilters,
  });

  final TextEditingController controller;
  final bool filtersOn; // some filter is chosen
  final bool filtersOpen;
  final VoidCallback onChanged;
  final VoidCallback onFilters;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: CnvColors.surface,
        border: Border.all(color: CnvColors.border),
        borderRadius: BorderRadius.circular(CnvSizes.buttonRadius),
      ),
      child: Row(
        children: [
          const SizedBox(width: 14),
          const Icon(Icons.search, size: 20, color: CnvColors.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              textInputAction: TextInputAction.search,
              onChanged: (_) => onChanged(),
              style: CnvText.body,
              decoration: InputDecoration(
                hintText: 'Cerca un titolo',
                hintStyle: CnvText.body.copyWith(color: CnvColors.textMuted),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            IconButton(
              tooltip: 'Cancella',
              icon: const Icon(Icons.close, size: 20),
              onPressed: () {
                controller.clear();
                onChanged();
              },
            ),
          const SizedBox(height: 44, child: VerticalDivider(width: 1, color: CnvColors.border)),
          Semantics(
            expanded: filtersOpen,
            child: TextButton.icon(
              onPressed: onFilters,
              style: TextButton.styleFrom(
                foregroundColor: filtersOn ? CnvColors.accent : CnvColors.text,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600),
              ),
              icon: const Icon(Icons.filter_list, size: 18),
              label: const Text('Filtri'),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChoice extends StatelessWidget {
  const _FilterChoice({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      shape: const StadiumBorder(),
      side: BorderSide(color: selected ? CnvColors.text : CnvColors.border),
      backgroundColor: CnvColors.surface,
      selectedColor: CnvColors.text,
      labelStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: selected ? CnvColors.background : CnvColors.text,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
      onSelected: (_) => onTap(),
    );
  }
}

InputDecoration _filterBox() => InputDecoration(
      filled: true,
      fillColor: CnvColors.surface2,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CnvSizes.buttonRadius),
        borderSide: BorderSide.none,
      ),
    );

/// "Genere: Tutti i generi".
Widget _filterText(String name, String value) => Text.rich(
      TextSpan(children: [
        TextSpan(text: '$name: ', style: const TextStyle(color: CnvColors.textMuted)),
        TextSpan(text: value),
      ]),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: CnvText.body.copyWith(color: CnvColors.text),
    );

class _FilterMenu extends StatelessWidget {
  const _FilterMenu({
    required this.name,
    required this.value,
    required this.all,
    required this.options,
    required this.onChanged,
  });

  final String name;
  final String? value;
  final String all; // the choice that filters nothing
  final List<String> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String?>(
      initialValue: value,
      isExpanded: true,
      icon: const Icon(Icons.expand_more, size: 20, color: CnvColors.textMuted),
      decoration: _filterBox(),
      selectedItemBuilder: (_) => [for (final label in [all, ...options]) _filterText(name, label)],
      items: [
        DropdownMenuItem<String?>(value: null, child: Text(all, style: CnvText.body)),
        for (final o in options)
          DropdownMenuItem<String?>(value: o, child: Text(o, overflow: TextOverflow.ellipsis, style: CnvText.body)),
      ],
      onChanged: onChanged,
    );
  }
}

/// Looks like a [_FilterMenu], but opens something else.
class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.name, required this.value, required this.onTap});

  final String name;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(CnvSizes.buttonRadius),
        onTap: onTap,
        child: InputDecorator(
          decoration: _filterBox(),
          child: Row(
            children: [
              Expanded(child: _filterText(name, value)),
              const Icon(Icons.expand_more, size: 20, color: CnvColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// No film passes the search and the filters.
class _NoResults extends StatelessWidget {
  const _NoResults({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          const Text('Nessun film in sala con questi filtri.', textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(64, 48),
              backgroundColor: CnvColors.surface2,
              foregroundColor: CnvColors.text,
            ),
            onPressed: onClear,
            child: const Text('Togli filtri'),
          ),
        ],
      ),
    );
  }
}

/// No film at all in theaters.
class _NothingInSala extends StatelessWidget {
  const _NothingInSala();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 72),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(color: CnvColors.surface, shape: BoxShape.circle),
            child: const Icon(Icons.local_movies_outlined, size: 30, color: CnvColors.textMuted),
          ),
          const SizedBox(height: 16),
          const Text(
            'Nessun film in programmazione.',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// The next film coming out, that opens the In uscita page.
class _ComingRow extends StatelessWidget {
  const _ComingRow({required this.coming, required this.onTap});

  final ComingFilm coming;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final date = parseDay(coming.first!);
    return Material(
      color: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CnvSizes.cardRadius),
        side: const BorderSide(color: CnvColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(CnvSizes.cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              SizedBox(
                width: 40,
                child: Column(
                  children: [
                    Text('${date.day}', style: CnvText.section.copyWith(color: CnvColors.accent)),
                    Text(
                      shortMonth(date.month).toUpperCase(),
                      style: CnvText.small.copyWith(fontWeight: FontWeight.w600, color: CnvColors.accent),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'IN USCITA${coming.film.event ? ' · EVENTO' : ''}',
                      style: CnvText.small.copyWith(fontWeight: FontWeight.w600, letterSpacing: 1.2),
                    ),
                    const SizedBox(height: 3),
                    Text(coming.film.title, style: CnvText.body.copyWith(fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, size: 20, color: CnvColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// A film in "In sala": poster, title, data and votes, then its shows by cinema: those of
/// [day], or (null) today's or the next ones.
class FilmCard extends StatelessWidget {
  const FilmCard({super.key, required this.film, required this.programme, required this.store, this.day});

  final Film film;
  final Programme programme;
  final DataStore store;
  final String? day;

  void _open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => FilmPage(film: film, store: store)));

  @override
  Widget build(BuildContext context) {
    final next = day == null ? programme.nextShows(film) : programme.showsOn(film, day!);
    // The cinema with the earliest show first
    DateTime firstStart(Map<String, List<UpcomingShow>> bySala) => sortedSalas(bySala).first.value.first.start;
    final cinemas = (next?.byCinema.entries.toList() ?? <MapEntry<String, Map<String, List<UpcomingShow>>>>[])
      ..sort((a, b) => firstStart(a.value).compareTo(firstStart(b.value)));
    final elsewhere = [for (final r in programme.cinemaReleases(film)) if (r.announced) r];
    return Card(
      color: CnvColors.surface,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  button: true,
                  label: 'Apri la scheda del film',
                  child: GestureDetector(onTap: () => _open(context), child: Poster(url: film.poster, width: 87)),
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
                      const SizedBox(height: 6),
                      FilmMeta(film: film),
                      if (film.since != null)
                        Text('In sala dal ${longDate(film.since!, programme.day)}', style: CnvText.secondary),
                      const SizedBox(height: 12),
                      VoteButtons(film: film, data: store.data!, today: programme.day, square: true),
                    ],
                  ),
                ),
              ],
            ),
            if (next != null) ...[
              const SizedBox(height: 16),
              const Divider(height: 1, thickness: 1, color: CnvColors.border),
              const SizedBox(height: 8),
              if (day == null && next.day != programme.day)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    'PROSSIMI SPETTACOLI: ${formatDay(next.day, programme.day).toUpperCase()}',
                    style: CnvText.small.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: CnvColors.accent,
                    ),
                  ),
                ),
              for (final (i, c) in cinemas.indexed) ...[
                if (i > 0) const SizedBox(height: 10),
                _CinemaName(cinema: store.data!.cinemasBySlug[c.key], slug: c.key, store: store),
                TimePills(bySala: c.value),
              ],
            ],
            if (elsewhere.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'In arrivo anche: ${elsewhere.map((r) => '${store.data!.cinemasBySlug[r.cinema]?.nameOnly ?? r.cinema}${r.date != null ? ' (dal ${longDate(r.date!, programme.day)})' : ''}').join(', ')}',
                  style: CnvText.small,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// "Cinema Unical · Rende", that opens the cinema's page.
class _CinemaName extends StatelessWidget {
  const _CinemaName({required this.cinema, required this.slug, required this.store});

  final Cinema? cinema;
  final String slug;
  final DataStore store;

  @override
  Widget build(BuildContext context) {
    final city = cinema?.city;
    return InkWell(
      onTap: () => openCinema(context, slug, store),
      child: Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 10),
        child: Text.rich(
          TextSpan(children: [
            TextSpan(
              text: cinema?.nameOnly ?? slug,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
                decorationColor: CnvColors.textMuted,
              ),
            ),
            if (city != null) TextSpan(text: ' · $city', style: const TextStyle(color: CnvColors.textMuted)),
          ]),
          style: CnvText.body,
        ),
      ),
    );
  }
}

/// "Non più in programmazione": gone from the cinemas' sites, waiting to become "uscito".
class _GoneSection extends StatelessWidget {
  const _GoneSection({required this.films, required this.data, required this.today, required this.store});

  final List<Film> films;
  final CnvData data;
  final String today;
  final DataStore store;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: CnvColors.surface,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          title: Text('Non più in programmazione (${films.length})', style: CnvText.body),
          subtitle: const Text('Spariti dai siti dei cinema, in attesa di essere segnati come usciti',
              style: TextStyle(fontSize: 12, color: CnvColors.textMuted)),
          children: [
            for (final f in films)
              ListTile(
                dense: true,
                title: Text(f.title),
                subtitle: Text(_exitText(f), style: const TextStyle(color: CnvColors.textMuted)),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => FilmPage(film: f, store: store))),
              ),
          ],
        ),
      ),
    );
  }

  String _exitText(Film f) {
    if (f.lastSeen == null) return '';
    final days = f.event ? data.settings.daysToUscitoEvento : data.settings.daysToUscito;
    return "Visto l'ultima volta ${formatDay(f.lastSeen!, today)} · uscito dalle sale dal "
        '${longDate(addDays(f.lastSeen!, days), today)} se non ricompare';
  }
}
