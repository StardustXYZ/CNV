import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/changelog.dart';
import 'data/repository.dart';
import 'pages/cinema_page.dart';
import 'pages/in_sala_page.dart';
import 'pages/in_uscita_page.dart';
import 'pages/page_placeholder.dart';
import 'pages/update_widgets.dart';
import 'pages/visti_page.dart';
import 'pages/voti_page.dart';
import 'pages/watchlist_page.dart';
import 'theme.dart';

/// One page of the app, as listed in the bottom menu.
class CnvPage {
  const CnvPage(this.label, this.icon, this.selectedIcon, this.description);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String description;
}

/// The pages, in the same order as the menu of the web version.
const cnvPages = [
  CnvPage(
    'In sala',
    Icons.local_movies_outlined,
    Icons.local_movies,
    'I film in programmazione nei cinema di Cosenza e Rende, con gli orari di oggi.',
  ),
  CnvPage(
    'In uscita',
    Icons.event_outlined,
    Icons.event,
    'I film annunciati dai cinema, in elenco e nel calendario del mese.',
  ),
  CnvPage(
    'Watchlist',
    Icons.bookmark_outline,
    Icons.bookmark,
    'I film segnati V o ? usciti dalle sale, da portare su Letterboxd.',
  ),
  CnvPage(
    'Visti',
    Icons.check_circle_outline,
    Icons.check_circle,
    'I film che hai visto al cinema, con le statistiche.',
  ),
  CnvPage(
    'Voti',
    Icons.how_to_vote_outlined,
    Icons.how_to_vote,
    'I tuoi voti, la loro copia, l’account e le notifiche.',
  ),
];

/// The app's frame: title bar with the data status, the pages side by side (swipe to
/// move) and the bottom menu.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.store, this.changelog});

  final DataStore store;
  final ChangelogStore? changelog;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _pager = PageController();
  late final DataStore _store = widget.store;
  int _current = 0;
  final _scrollers = List.generate(cnvPages.length, (_) => ScrollController()); // one per page, to go back to the top

  @override
  void initState() {
    super.initState();
    // On the first open after an update: what is new, once
    widget.changelog?.unseen().then((changes) async {
      if (changes.isEmpty || !mounted) return;
      await widget.changelog!.markSeen();
      if (mounted) await showChangelog(context, changes);
    });
  }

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
    setState(() => _current = index);
    _pager.animateToPage(index, duration: const Duration(milliseconds: 250), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final ready = _store.data != null;
        return Title(
          title: '${cnvPages[_current].label} · CNV',
          color: CnvColors.background,
          child: Scaffold(
            drawer: CinemaDrawer(store: _store), // ☰: the cinemas, as the menu of the web version
            appBar: CnvHeader(store: _store),
            body: Column(
              children: [
                const UpdateBanner(),
                Expanded(
                  child: _store.state == LoadState.error
                      ? NoDataMessage(onRetry: _store.refresh, retrying: _store.refreshing)
                      : PageView(
                          controller: _pager,
                          onPageChanged: (index) => setState(() => _current = index),
                          children: [
                            if (ready) InSalaPage(store: _store, scroll: _scrollers[0]) else PagePlaceholder(page: cnvPages[0]),
                            if (ready) InUscitaPage(store: _store, scroll: _scrollers[1]) else PagePlaceholder(page: cnvPages[1]),
                            if (ready) WatchlistPage(store: _store, scroll: _scrollers[2]) else PagePlaceholder(page: cnvPages[2]),
                            if (ready) VistiPage(store: _store, scroll: _scrollers[3]) else PagePlaceholder(page: cnvPages[3]),
                            VotiPage(store: _store, scroll: _scrollers[4]),
                          ],
                        ),
                ),
              ],
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _current,
              onDestinationSelected: _onTab,
              destinations: [
                for (final page in cnvPages)
                  NavigationDestination(icon: Icon(page.icon), selectedIcon: Icon(page.selectedIcon), label: page.label),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The header of the app: the name, when the data was made and the refresh button.
class CnvHeader extends StatelessWidget implements PreferredSizeWidget {
  const CnvHeader({super.key, required this.store});

  final DataStore store;

  static const _barHeight = 68.0;

  @override
  Size get preferredSize => const Size.fromHeight(_barHeight);

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: CnvColors.background,
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: _barHeight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  const DrawerButton(),
                  const SizedBox(width: 4),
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
        text += ' · senza connessione';
        color = CnvColors.yellow;
      } else if (store.stale) {
        text += ' · dati vecchi';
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
            const Icon(Icons.cloud_off, size: 48, color: CnvColors.textMuted),
            const SizedBox(height: 12),
            const Text(
              'Non riesco a scaricare i dati.\nControlla la connessione e riprova.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, height: 1.4),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: retrying ? null : onRetry, child: Text(retrying ? 'Riprovo…' : 'Riprova')),
          ],
        ),
      ),
    );
  }
}
