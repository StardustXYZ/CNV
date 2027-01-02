import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/repository.dart';
import 'pages/in_sala_page.dart';
import 'pages/in_uscita_page.dart';
import 'pages/profilo_page.dart';
import 'pages/update_widgets.dart';
import 'theme.dart';
import 'widgets/cinema_motion.dart';
import 'widgets/cinema_shapes.dart';
import 'widgets/wide.dart';
import 'l10n/tr.dart';

/// One page of the app, as listed in the bottom menu.
class CnvPage {
  const CnvPage(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// The pages, in the same order as the menu of the web version.
List<CnvPage> get cnvPages => [
  CnvPage(
    tr.tabNow,
    Icons.local_movies_outlined,
    Icons.local_movies,
  ),
  CnvPage(
    tr.tabSoon,
    Icons.event_outlined,
    Icons.event,
  ),
  CnvPage(
    tr.tabProfile,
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

class _HomeShellState extends State<HomeShell> with SingleTickerProviderStateMixin {
  late final DataStore _store = widget.store;
  final _current = ValueNotifier(HomeShell.openPage); // only the menu follows it: the pages are not built again
  late final _pager = PageController(initialPage: _current.value);
  late final _fade = AnimationController(vsync: this, duration: const Duration(milliseconds: 160), value: 1);
  late final _light = Tween(begin: 0.25, end: 1.0).chain(CurveTween(curve: Curves.easeOut)).animate(_fade);
  final _scrollers = List.generate(cnvPages.length, (_) => ScrollController()); // one per page, to go back to the top

  @override
  void dispose() {
    _pager.dispose();
    _fade.dispose();
    _current.dispose();
    for (final s in _scrollers) {
      s.dispose();
    }
    super.dispose();
  }

  /// A tap on the menu: another page, or (on the one already open) back to the top of it.
  void _onTab(int index) {
    if (index != _current.value) return _goTo(index);
    final scroller = _scrollers[index];
    if (scroller.hasClients && scroller.offset > 0) {
      scroller.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
    }
  }

  /// Straight to the page: sliding there would go through the ones in between, building them on the
  /// way and lighting up their icons one after the other.
  void _goTo(int index) {
    HapticFeedback.selectionClick();
    _pager.jumpToPage(index);
    if (!MediaQuery.disableAnimationsOf(context)) _fade.forward(from: 0);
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
        final pages = [
          if (ready) InSalaPage(store: _store, scroll: _scrollers[0], onOpenComing: () => _goTo(1)) else waiting,
          if (ready) InUscitaPage(store: _store, scroll: _scrollers[1]) else waiting,
          ProfiloPage(store: _store, scroll: _scrollers[2], waiting: waiting),
        ];
        return ValueListenableBuilder(
          valueListenable: _current,
          builder: (context, current, page) =>
              Title(title: '${cnvPages[current].label} · CNV', color: CnvColors.background, child: page!),
          child: Scaffold(
            appBar: CnvHeader(
              store: _store,
              tabs: wide
                  ? ValueListenableBuilder(
                      valueListenable: _current,
                      builder: (context, current, _) =>
                          WideTabs(labels: [for (final p in cnvPages) p.label], current: current, onTap: _onTab),
                    )
                  : null,
            ),
            body: Column(
              children: [
                const UpdateBanner(),
                Expanded(
                  child: FadeTransition(
                    opacity: _light,
                    child: PageView(
                      controller: _pager,
                      onPageChanged: (index) => _current.value = HomeShell.openPage = index,
                      children: [
                        for (final (i, p) in pages.indexed) _KeptPage(index: i, current: _current, child: p),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            bottomNavigationBar: wide
                ? null
                : ValueListenableBuilder(
                    valueListenable: _current,
                    builder: (context, current, _) => _BottomMenu(current: current, onTap: _onTab),
                  ),
          ),
        );
      },
    );
  }
}

/// A page that stays ready once opened, so going back to it costs nothing. While another one is open its
/// animations stand still.
class _KeptPage extends StatefulWidget {
  const _KeptPage({required this.index, required this.current, required this.child});

  final int index;
  final ValueListenable<int> current;
  final Widget child;

  @override
  State<_KeptPage> createState() => _KeptPageState();
}

class _KeptPageState extends State<_KeptPage> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ValueListenableBuilder(
      valueListenable: widget.current,
      builder: (context, current, page) => TickerMode(enabled: current == widget.index, child: page!),
      child: widget.child,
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
              Text(tr.loadingShowtimes, style: CnvText.secondary),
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
                    tooltip: tr.refreshData,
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
      text = store.refreshing ? tr.loadingData : tr.noData;
    } else {
      final when = data.generatedAt.toLocal();
      text = tr.dataUpdated(when.day, when.month, _two(when.hour), _two(when.minute));
      if (store.offline) {
        text = tr.offlineCopy(when.day, when.month);
        color = CnvColors.yellow;
      } else if (store.stale) {
        // Calendar days, in UTC so that a clock change does not count
        final now = store.now;
        final days = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(when.year, when.month, when.day)).inDays;
        text = days == 1 ? tr.dataYesterday : tr.dataDaysAgo(days);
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
            Text(tr.noDataTitle, textAlign: TextAlign.center, style: CnvText.section.copyWith(fontSize: 28)),
            const SizedBox(height: 8),
            Text(
              tr.noDataText,
              textAlign: TextAlign.center,
              style: CnvText.body.copyWith(color: CnvColors.textMuted),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: retrying ? null : onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(retrying ? tr.retrying : tr.retry),
            ),
          ],
        ),
      ),
    );
  }
}
