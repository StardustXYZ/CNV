import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/cinema_order.dart';
import '../data/device_words.dart';
import '../data/models.dart';
import '../data/places.dart';
import '../data/position.dart';
import '../data/repository.dart';
import '../theme.dart';
import '../widgets/cinema_map.dart';
import '../widgets/cinema_request_sheet.dart';
import '../widgets/letterboxd_widgets.dart';
import '../widgets/page_parts.dart';
import '../widgets/wide.dart';

/// Further than this from every cinema, the user is out of the area of CNV.
const farKm = 50.0;

/// "I miei cinema": a switch for each cinema, sorted by distance once the position is known,
/// under the map. The first time it asks whether to keep that order: then it is sorted by itself. With [first] it is the first page of a new install, "Quali cinema segui?":
/// there the map comes only with the position.
class MyCinemasPage extends StatefulWidget {
  const MyCinemasPage({super.key, required this.store, required this.onDone, this.first = false});

  final DataStore store;
  final ValueChanged<bool> onDone; // the page can go; false when the choice holds only until the app is closed
  final bool first;

  @override
  State<MyCinemasPage> createState() => _MyCinemasPageState();
}

class _MyCinemasPageState extends State<MyCinemasPage> {
  /// Only the switches touched here. The others follow the choice saved: the one of the
  /// account may arrive while the page is open, and must not be undone.
  final _touched = <String, bool>{};
  String? _selected; // the pin touched
  Place? _me;
  bool _near = false; // sorted from the nearest; by name otherwise
  bool? _order; // the order kept, null when never chosen
  PositionProblem? _problem;
  bool _finding = false, _saving = false;
  bool _mapDown = false; // no connection: only the list
  final _rows = <String, GlobalKey>{};

  Set<String> get _on {
    final saved = {for (final c in widget.store.mine!.cinemas) c.slug};
    return {
      for (final c in widget.store.data!.cinemas)
        if (_touched[c.slug] ?? saved.contains(c.slug)) c.slug,
    };
  }

  double? _km(Cinema c) => _me == null || c.place == null ? null : kmBetween(_me!, c.place!);

  List<Cinema> _sorted() {
    final all = [...widget.store.data!.cinemas]; // by name, as in data.json
    if (_me == null || !_near) return all;
    // Without a place: at the end, by name
    final order = {for (final (i, c) in all.indexed) c.slug: i};
    return all
      ..sort((a, b) {
        final byKm = (_km(a) ?? double.infinity).compareTo(_km(b) ?? double.infinity);
        return byKm != 0 ? byKm : order[a.slug]! - order[b.slug]!;
      });
  }

  @override
  void initState() {
    super.initState();
    _sortAtOnce();
  }

  Future<void> _sortAtOnce() async {
    final order = await cinemaOrder.read();
    if (!mounted || _order != null) return;
    _order = order;
    if (order != true) return; // the position is read only for who chose to keep that order
    final me = await devicePosition.known();
    // Too late once the page is in use: the rows must not move under the finger
    if (me == null || !mounted || _me != null || _finding || _touched.isNotEmpty || _selected != null) return;
    setState(() {
      _me = me;
      _near = true;
      _problem = null;
    });
  }

  /// After the first time the position sorts the list: keep it so, or go back to the names.
  /// Closed without an answer, it asks again the next time.
  Future<void> _askOrder() async {
    final near = await showDialog<bool>(
      context: context,
      builder: (dialog) => CnvDialog(
        title: 'Tieni quest’ordine?',
        confirm: 'Per distanza',
        cancel: 'Alfabetico',
        onCancel: () => Navigator.of(dialog).pop(false),
        onConfirm: () => Navigator.of(dialog).pop(true),
        children: [
          Text(
            'Ora i cinema sono dal più vicino a te. Se scegli “Per distanza” li trovi sempre così: CNV legge la '
            'posizione quando apri questa pagina. Puoi cambiare idea quando vuoi.',
            style: CnvText.body,
          ),
        ],
      ),
    );
    if (near != null && mounted) await _keep(near);
  }

  Future<void> _keep(bool near) async {
    setState(() => _near = _order = near);
    final saved = await cinemaOrder.choose(near: near);
    if (!saved && mounted) say(context, 'Scelta non salvata $onThisDevice: libera un po’ di spazio e riprova.');
  }

  Future<void> _find() async {
    setState(() {
      _finding = true;
      _problem = null;
    });
    Place? me;
    PositionProblem? problem;
    try {
      me = await devicePosition.find();
    } on PositionProblem catch (why) {
      problem = why;
    }
    if (!mounted) return;
    setState(() {
      _finding = false;
      _problem = problem;
      _me = me ?? _me;
      if (me != null) _near = true;
    });
    if (me != null && _order == null) await _askOrder();
  }

  void _select(String slug) {
    setState(() => _selected = slug);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _rows[slug]?.currentContext;
      if (row == null || !row.mounted) return;
      // Only as far as needed: the map stays in sight
      for (final policy in const [ScrollPositionAlignmentPolicy.keepVisibleAtEnd, ScrollPositionAlignmentPolicy.keepVisibleAtStart]) {
        Scrollable.ensureVisible(row, duration: const Duration(milliseconds: 200), alignmentPolicy: policy);
      }
    });
  }

  Future<void> _save() async {
    var saved = true;
    if (_touched.isNotEmpty) {
      final on = _on;
      setState(() => _saving = true);
      saved = await widget.store.myCinemas.choose({
        for (final c in widget.store.data!.cinemas)
          if (!on.contains(c.slug)) c.slug,
      });
      if (!mounted) return;
      if (!saved) say(context, 'Scelta non salvata $onThisDevice: libera un po’ di spazio e riprova.');
    }
    widget.onDone(saved);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final wide = isWide(context);
        final cinemas = _sorted();
        final mapWanted = cinemas.any((c) => c.place != null) && (!widget.first || _me != null);
        final map = mapWanted && !_mapDown;
        final height = MediaQuery.sizeOf(context).height;
        final title = Text(
          widget.first ? 'QUALI CINEMA SEGUI?' : 'I MIEI CINEMA',
          semanticsLabel: widget.first ? 'Quali cinema segui?' : 'I miei cinema',
          style: CnvText.pageTitle,
        );
        final button = FilledButton(
          onPressed: _saving || _on.isEmpty ? null : _save,
          child: Text(widget.first ? 'Continua' : 'Salva'),
        );
        final missing = Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, CnvSizes.touchTarget)),
            onPressed: () => openCinemaRequests(context),
            child: const Text('Manca un cinema?'),
          ),
        );
        final content = [
          if (widget.first || wide) ...[title, const SizedBox(height: 10)],
          if (widget.first) ...[
            Text(
              'Vedi solo i loro spettacoli. Li cambi quando vuoi in Profilo.',
              style: CnvText.body.copyWith(color: CnvColors.textMuted),
            ),
            const SizedBox(height: 14),
          ],
          if (map && !wide) ...[
            SizedBox(height: (height * 0.36).clamp(150, 290), child: _map(cinemas)),
            const SizedBox(height: 12),
          ],
          if (mapWanted && _mapDown) ...[_noMap(), const SizedBox(height: 4)],
          ..._position(cinemas),
          const SizedBox(height: 8),
          _list(cinemas, numbers: map),
          if (!widget.first) ...[
            const SizedBox(height: 12),
            Text(
              'Dei cinema spenti non vedi spettacoli e annunci, e non ricevi notifiche. I tuoi voti restano. Almeno uno deve essere acceso.',
              style: CnvText.secondary,
            ),
            if (!(wide && map)) missing,
          ],
        ];
        final Widget body;
        if (wide && map) {
          body = WideColumns(
            sideWidth: null,
            side: [
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: content),
              button,
              if (!widget.first) missing, // under the button, that stays in sight
            ],
            main: [SizedBox(height: math.max(160, math.min(590, height - 140)), child: _map(cinemas))],
          );
        } else {
          final margin = sideMargin(context, 560);
          body = Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(margin, widget.first ? 32 : 4, margin, 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: content),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(margin, 8, margin, 16),
                child: SizedBox(width: double.infinity, child: button),
              ),
            ],
          );
        }
        final page = Scaffold(
          appBar: widget.first ? null : AppBar(title: wide ? null : const Text('I miei cinema')),
          body: SafeArea(child: body),
        );
        return widget.first ? Title(title: 'CNV', color: CnvColors.background, child: page) : page;
      },
    );
  }

  Widget _map(List<Cinema> cinemas) => CinemaMap(
        source: widget.store.data!.map,
        cinemas: cinemas,
        followed: _on,
        selected: _selected,
        onSelect: _select,
        onUnavailable: () => setState(() => _mapDown = true),
        me: _me,
      );

  bool _far(List<Cinema> cinemas) {
    final all = [for (final c in cinemas) ?_km(c)];
    return all.isNotEmpty && all.reduce(math.min) > farKm;
  }

  Widget _noMap() => Row(
        children: [
          Expanded(child: Text('La mappa non si carica: controlla la connessione.', style: CnvText.secondary)),
          TextButton(onPressed: () => setState(() => _mapDown = false), child: const Text('Riprova')),
        ],
      );

  /// The button for the position, or what came out of it.
  List<Widget> _position(List<Cinema> cinemas) {
    if (cinemas.every((c) => c.place == null)) return const []; // an old copy of the data: nothing to sort by
    if (_me != null) {
      return [
        Text(
          _far(cinemas)
              ? 'Sei lontano: per ora CNV copre Cosenza e Rende.'
              : _near
                  ? 'Dal più vicino a te, in linea d’aria. La posizione è approssimativa.'
                  : 'In ordine alfabetico. Le distanze sono in linea d’aria e approssimative.',
          style: CnvText.secondary,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, CnvSizes.touchTarget)),
            onPressed: () => _keep(!_near),
            child: Text(_near ? 'Usa l’ordine alfabetico' : 'Ordina per distanza'),
          ),
        ),
      ];
    }
    return [
      FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: CnvColors.surface2, foregroundColor: CnvColors.text),
        onPressed: _finding ? null : _find,
        icon: const Icon(Icons.my_location, size: 19),
        label: Text(_finding ? 'Cerco la posizione…' : 'Usa la mia posizione'),
      ),
      const SizedBox(height: 8),
      if (_problem case final problem?) ...[
        Semantics(
          liveRegion: true,
          child: StatusNote(
            switch (problem) {
              PositionProblem.denied => 'Senza la posizione i cinema restano in ordine di nome.',
              PositionProblem.blocked => kIsWeb
                  ? 'Il browser non dà la posizione a CNV. Puoi permetterla dalle impostazioni del sito.'
                  : 'CNV non ha il permesso per la posizione. Puoi darlo dalle impostazioni del telefono.',
              PositionProblem.off => 'La posizione del telefono è spenta. Accendila e riprova.',
              PositionProblem.unavailable => 'La posizione non arriva. Riprova tra poco, o scegli dall’elenco.',
            },
            tone: NoteTone.warn,
          ),
        ),
        if (!kIsWeb && (problem == PositionProblem.blocked || problem == PositionProblem.off))
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => devicePosition.openSettings(problem),
              child: const Text('Apri le impostazioni'),
            ),
          ),
      ] else
        Text('Serve solo a ordinarli per distanza. Resta $onThisDevice.', style: CnvText.secondary),
    ];
  }

  Widget _list(List<Cinema> cinemas, {required bool numbers}) {
    final on = _on;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, c) in cinemas.indexed) ...[
          if (i > 0) Divider(height: 1, color: CnvColors.border),
          Material(
            key: _rows.putIfAbsent(c.slug, GlobalKey.new),
            color: numbers && c.slug == _selected ? CnvColors.accent.withValues(alpha: 0.16) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            clipBehavior: Clip.antiAlias,
            child: SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 6),
              secondary: numbers
                  ? SizedBox.square(
                      dimension: 26,
                      child: c.place == null ? null : CinemaNumber(i + 1, on: on.contains(c.slug)),
                    )
                  : null,
              title: Text(c.nameOnly, style: CnvText.body.copyWith(fontWeight: FontWeight.w600)),
              subtitle: switch ([?c.city, if (_km(c) case final km?) formatKm(km)]) {
                [] => null,
                final words => Text(words.join(' · '), style: CnvText.secondary),
              },
              value: on.contains(c.slug),
              onChanged: _saving || (on.length == 1 && on.contains(c.slug))
                  ? null
                  : (follow) => setState(() => _touched[c.slug] = follow),
            ),
          ),
        ],
      ],
    );
  }
}
