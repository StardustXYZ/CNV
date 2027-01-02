import 'package:flutter/material.dart';

import '../data/letterboxd.dart';
import '../data/personal.dart';
import '../data/repository.dart';
import '../theme.dart';
import '../widgets/cinema_motion.dart';
import '../widgets/page_parts.dart';
import '../widgets/wide.dart';
import 'account_page.dart';
import 'settings_page.dart';
import 'visti_page.dart';
import 'watchlist_page.dart';
import '../data/device_words.dart';
import '../l10n/tr.dart';

/// "Profilo": the ticket with who is signed in and the votes, then the films of the Watchlist or
/// the ones seen. The gear opens the settings.
class ProfiloPage extends StatefulWidget {
  const ProfiloPage({super.key, required this.store, this.scroll, this.waiting});

  final DataStore store;
  final ScrollController? scroll; // to go back to the top (tap on the open tab)
  final Widget? waiting; // in place of the films, while there is no data

  /// The list open now: after a change of theme the app is built again and opens here.
  static bool seenOpen = true;

  @override
  State<ProfiloPage> createState() => _ProfiloPageState();
}

class _ProfiloPageState extends State<ProfiloPage> {
  final _ownScroll = ScrollController();
  final _export = GlobalKey();

  ScrollController get _scroll => widget.scroll ?? _ownScroll;

  @override
  void dispose() {
    _ownScroll.dispose();
    super.dispose();
  }

  void _openSettings() =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SettingsPage(store: widget.store)));

  /// Down to the box of the export, under the films. Far down it is not built yet: a screen at a time.
  Future<void> _toExport() async {
    for (var i = 0; i < 200 && mounted && _scroll.hasClients; i++) {
      if (_export.currentContext case final box? when box.mounted) {
        return Scrollable.ensureVisible(
          box,
          alignment: 0.9,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }
      final position = _scroll.position;
      if (position.pixels >= position.maxScrollExtent) return;
      _scroll.jumpTo((position.pixels + position.viewportDimension).clamp(0, position.maxScrollExtent));
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final data = store.data;
    final personal = PersonalScope.of(context);
    final seenOpen = ProfiloPage.seenOpen;
    final who = [
      Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(tr.profileUpper, semanticsLabel: tr.tabProfile, style: CnvText.pageTitle),
            ),
          ),
          IconButton(
            tooltip: tr.settings,
            onPressed: _openSettings,
            padding: EdgeInsets.zero,
            alignment: Alignment.centerRight, // in line with the edge of the page
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      const SizedBox(height: 12),
      const AccountTicket(),
      const AccountStatus(),
      if (store.myCinemas.notInAccount) ...[
        const SizedBox(height: 10),
        StatusNote(tr.cinemasNotInAccount(onThisDevice), tone: NoteTone.warn),
      ],
    ];
    if (data == null) {
      return ListView(
        controller: _scroll,
        padding: EdgeInsets.fromLTRB(sideMargin(context, 720), 8, sideMargin(context, 720), 24),
        children: [...who, if (widget.waiting case final w?) SizedBox(height: 380, child: w)],
      );
    }

    final choice = SegmentedChoice(
      options: [
        (false, tr.tabWatchlist, watchlistFilms(data, personal).where((f) => !personal.exported.containsKey(f.id)).length),
        (true, tr.tabSeen, seenFilms(data, personal).length),
      ],
      value: seenOpen,
      onChanged: (seen) => setState(() => ProfiloPage.seenOpen = seen),
    );
    final wide = isWide(context);
    final films = seenOpen
        ? seenParts(context, store, exportKey: _export, onExport: _toExport)
        : watchlistParts(context, store, exportKey: _export, onExport: _toExport);

    // On a PC: who you are on the left, your films on the right
    if (wide) {
      return ClapRefresh(
        onRefresh: store.refresh,
        child: WideColumns(
          controller: _scroll,
          sideWidth: 400,
          side: [Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: who)],
          main: [Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [choice, const SizedBox(height: 16), ...films])],
        ),
      );
    }
    return ClapRefresh(
      onRefresh: store.refresh,
      child: ListView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(CnvSizes.pageMargin, 8, CnvSizes.pageMargin, 24),
        children: [...who, const SizedBox(height: 16), choice, const SizedBox(height: 16), ...films],
      ),
    );
  }
}
