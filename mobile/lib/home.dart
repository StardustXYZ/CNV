import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/repository.dart';
import 'pages/in_sala_page.dart';
import 'pages/in_uscita_page.dart';
import 'pages/profilo_page.dart';
import 'pages/update_widgets.dart';
import 'pages/visti_page.dart';
import 'pages/watchlist_page.dart';
import 'theme.dart';
import 'widgets/cinema_motion.dart';
import 'widgets/cinema_shapes.dart';
import 'widgets/wide.dart';

/// One page of the app, as listed in the bottom menu.
class CnvPage {
  const CnvPage(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// The pages, in the same order as the menu of the web version.
const cnvPages = [
  CnvPage(
    'In sala',
    Icons.local_movies_outlined,
    Icons.local_movies,
  ),
  CnvPage(
    'In uscita',
    Icons.event_outlined,
    Icons.event,
  ),
  CnvPage(
    'Watchlist',
    Icons.bookmark_outline,
    Icons.bookmark,
  ),
  CnvPage(
    'Visti',
    Icons.visibility_outlined,
    Icons.visibility,
  ),
  CnvPage(
    'Profilo',
    Icons.person_outline,
    Icons.person,
  ),
];

/// The app's frame: title bar with the data status, the pages side by side (swipe to
/// move) and the bottom menu.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.store});

  final DataStore store;

  /// The page open now: after a change of theme the app is built again and opens here.
  static int openPage = 0;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late final _pager = PageController(initialPage: _current);
  late final DataStore _store = widget.store;
  int _current = HomeShell.openPage;
  final _scrollers = List.generate(cnvPages.length, (_) => ScrollController()); // one per page, to go back to the top

  @override
  void dispose() {
    _pager.dispose();
    for (final s in _scrollers) {
      s.dispose();
    }
    super.dispose();
  }

  /// A tap on the menu: another page, or (on the one already open) back to the top of it.
  void _onTab(int index) {
    if (index != _current) return _goTo(index);
    final scroller = _scrollers[index];
    if (scroller.hasClients && scroller.offset > 0) {
      scroller.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
    }
  }

  void _goTo(int index) {
    HapticFeedback.selectionClick();
    setState(() => _current = HomeShell.openPage = index);
    _pager.animateToPage(index, duration: const Duration(milliseconds: 250), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final ready = _store.data != null;
        // Without data the pages say so, but the menu and Profilo still work
        final waiting = _store.state == LoadState.error
            ? NoDataMessage(onRetry: _store.refresh, retrying: _store.refreshing)
            : const LoadingMessage();
        return Title(
          title: '${cnvPages[_current].label} · CNV',
          color: CnvColors.background,
          child: Scaffold(
            appBar: CnvHeader(
              store: _store,
              tabs: wide
                  ? WideTabs(labels: [for (final p in cnvPages) p.label], current: _current, onTap: _onTab)
                  : null,
            ),
            body: Column(
              children: [
                const UpdateBanner(),
                Expanded(
                  child: PageView(
                    controller: _pager,
                    onPageChanged: (index) => setState(() => _current = HomeShell.openPage = index),
                    children: [
                      if (ready) InSalaPage(store: _store, scroll: _scrollers[0], onOpenComing: () => _goTo(1)) else waiting,
                      if (ready) InUscitaPage(store: _store, scroll: _scrollers[1]) else waiting,
                      if (ready) WatchlistPage(store: _store, scroll: _scrollers[2]) else waiting,
                      if (ready) VistiPage(store: _store, scroll: _scrollers[3]) else waiting,
                      ProfiloPage(store: _store, scroll: _scrollers[4]),
                    ],
                  ),
                ),
              ],
            ),
            bottomNavigationBar: wide ? null : _BottomMenu(current: _current, onTap: _onTab),
          ),
        );
      },
    );
  }
}

/// The bottom menu, with a line on top of the open page.
class _BottomMenu extends StatelessWidget {
  const _BottomMenu({required this.current, required this.onTap});

  final int current;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final count = cnvPages.length;
    return Stack(
      children: [
        NavigationBar(
          selectedIndex: current,
          onDestinationSelected: onTap,
          destinations: [
            for (final page in cnvPages)
              NavigationDestination(icon: Icon(page.icon), selectedIcon: Icon(page.selectedIcon), label: page.label),
          ],
        ),
        Positioned(top: 0, left: 0, right: 0, child: Divider(height: 1, thickness: 1, color: CnvColors.border)),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 3,
          child: IgnorePointer(
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              alignment: Alignment(-1 + 2 * current / (count - 1), 0),
              child: FractionallySizedBox(
                widthFactor: 1 / count,
                child: FractionallySizedBox(
                  widthFactor: 0.48,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: CnvColors.accent,
                      borderRadius: BorderRadius.vertical(bottom: Radius.circular(3)),
                    ),
                    child: SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The first download: no data yet. After a second (a slow connection) the count of a film leader.
class LoadingMessage extends StatefulWidget {
  const LoadingMessage({super.key});

  @override
  State<LoadingMessage> createState() => _LoadingMessageState();
}

class _LoadingMessageState extends State<LoadingMessage> {
  bool _slow = false;
  late final _wait = Timer(const Duration(seconds: 1), () => setState(() => _slow = true));

  @override
  void initState() {
    super.initState();
    _wait; // it starts here
  }

  @override
  void dispose() {
    _wait.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => !_slow
      ? const SizedBox.expand()
      : Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FilmLeader(),
              const SizedBox(height: 22),
              Text('Scarico gli orari dei cinema', style: CnvText.secondary),
            ],
          ),
        );
}

/// The header of the app: the name, when the data was made and the refresh button.
class CnvHeader extends StatelessWidget implements PreferredSizeWidget {
  const CnvHeader({super.key, required this.store, this.tabs});

  final DataStore store;
  final Widget? tabs; // on a wide screen, the menu of the pages between the name and the refresh button

  static const _barHeight = 68.0;

  @override
  Size get preferredSize => const Size.fromHeight(_barHeight);

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: CnvColors.background,
        shape: tabs == null ? null : Border(bottom: BorderSide(color: CnvColors.border)),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: _barHeight,
            child: Padding(
              padding: EdgeInsets.only(left: tabs == null ? 20 : 40, right: tabs == null ? 8 : 32),
              child: Row(
                children: [
                  if (tabs case final t?) ...[
                    SizedBox(
                      width: 250,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [const CnvTitle(), const SizedBox(height: 2), DataStatus(store: store)],
                      ),
                    ),
                    const SizedBox(width: 28),
                    Expanded(child: t),
                  ] else
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [const CnvTitle(), const SizedBox(height: 3), DataStatus(store: store)],
                      ),
                    ),
                  IconButton(
                    tooltip: 'Aggiorna i dati',
                    onPressed: store.refreshing ? null : store.refresh,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "CNV Chi ni vidimu?"
class CnvTitle extends StatelessWidget {
  const CnvTitle({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text('CNV', style: CnvText.brand),
        const SizedBox(width: 10),
        // On a narrow phone it shortens instead of overflowing
        Flexible(
          child: Text(
            'Chi ni vidimu?',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CnvText.secondary.copyWith(fontStyle: FontStyle.italic, height: 1),
          ),
        ),
      ],
    );
  }
}

/// Under the name: when the data was made, and whether it is the saved copy or old.
class DataStatus extends StatelessWidget {
  const DataStatus({super.key, required this.store});

  final DataStore store;

  static String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final data = store.data;
    String text;
    Color color = CnvColors.textMuted;
    if (data == null) {
      text = store.refreshing ? 'Scarico i dati…' : 'Nessun dato';
    } else {
      final when = data.generatedAt.toLocal();
      text = 'Dati aggiornati il ${when.day}/${when.month} alle ${_two(when.hour)}:${_two(when.minute)}';
      if (store.offline) {
        text = 'Senza connessione · copia del ${when.day}/${when.month}';
        color = CnvColors.yellow;
      } else if (store.stale) {
        // Calendar days, in UTC so that a clock change does not count
        final now = store.now;
        final days = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(when.year, when.month, when.day)).inDays;
        text = days == 1 ? 'Dati di ieri · ↻' : 'Dati di $days giorni fa · ↻';
        color = CnvColors.yellow;
      }
    }
    return Row(
      children: [
        Flexible(
          child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: CnvText.small.copyWith(color: color)),
        ),
        if (store.refreshing && data != null) ...[
          const SizedBox(width: 8),
          const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.5)),
        ],
      ],
    );
  }
}

/// No data at all: never downloaded and no saved copy.
class NoDataMessage extends StatelessWidget {
  const NoDataMessage({super.key, required this.onRetry, required this.retrying});

  final VoidCallback onRetry;
  final bool retrying;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const FilmReel(),
            const SizedBox(height: 20),
            Text('NESSUN DATO', textAlign: TextAlign.center, style: CnvText.section.copyWith(fontSize: 28)),
            const SizedBox(height: 8),
            Text(
              'Non riesco a scaricare i dati.\nControlla la connessione e riprova.',
              textAlign: TextAlign.center,
              style: CnvText.body.copyWith(color: CnvColors.textMuted),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: retrying ? null : onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(retrying ? 'Riprovo…' : 'Riprova'),
            ),
          ],
        ),
      ),
    );
  }
}
