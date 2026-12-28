import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/personal.dart';
import '../data/repository.dart';
import '../data/theme_choice.dart';
import '../theme.dart';
import '../widgets/cinema_motion.dart';
import '../widgets/letterboxd_widgets.dart';
import '../widgets/page_parts.dart';
import '../widgets/spring_sheet.dart';
import '../widgets/vote_buttons.dart';
import '../widgets/wide.dart';
import 'account_page.dart';
import 'my_cinemas_box.dart';
import 'update_widgets.dart';
import '../data/device_words.dart';
import '../l10n/tr.dart';

/// "Profilo": the ticket with who is signed in and the votes, then a row for each thing to set,
/// which opens its sheet.
class ProfiloPage extends StatelessWidget {
  const ProfiloPage({super.key, required this.store, this.scroll});

  final DataStore store;
  final ScrollController? scroll; // to go back to the top (tap on the open tab)

  @override
  Widget build(BuildContext context) {
    final theme = ThemeScope.of(context).palette;
    final who = [
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(tr.profileUpper, semanticsLabel: tr.tabProfile, style: CnvText.pageTitle),
      ),
      const AccountTicket(),
      const AccountStatus(),
    ];
    final follow = [
      if (store.data?.cinemas.isNotEmpty ?? false) MyCinemasRow(store: store),
      if (NotificationsRow.shown(context)) const NotificationsRow(),
    ];
    final settings = [
      if (follow.isNotEmpty) RowGroup(title: tr.whatYouFollow, rows: follow),
      if (store.myCinemas.notInAccount) ...[
        const SizedBox(height: 10),
        StatusNote(
          tr.cinemasNotInAccount(onThisDevice),
          tone: NoteTone.warn,
        ),
      ],
      RowGroup(
        title: 'App',
        rows: [
          ProfileRow(
            icon: Icons.palette_outlined,
            title: tr.colours,
            value: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final v in votes) ...[_Dot(voteColors[v]!), const SizedBox(width: 4)],
                const SizedBox(width: 2),
                Flexible(child: Text(theme.label, overflow: TextOverflow.ellipsis)),
              ],
            ),
            onTap: () => showSpringBottomSheet<void>(context: context, builder: (_) => const ThemeSheet()),
          ),
          ProfileRow(icon: Icons.save_outlined, title: tr.votesCopy, onTap: () => _openCopy(context)),
        ],
      ),
    ];
    const info = [AppInfoRows(), AccountActions()];

    // On a PC: who you are and what you follow on the left, the app and the account on the right
    if (isWide(context)) {
      return ClapRefresh(
        onRefresh: store.refresh,
        child: WideColumns(
          controller: scroll,
          sideWidth: null,
          side: [Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: who)],
          main: [Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...settings, ...info])],
        ),
      );
    }

    return ClapRefresh(
      onRefresh: store.refresh,
      // A short page: all of it is built at once (a ListView would leave the bottom unbuilt)
      child: SingleChildScrollView(
        controller: scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(CnvSizes.pageMargin, 8, CnvSizes.pageMargin, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [...who, ...settings, ...info],
        ),
      ),
    );
  }

  /// The sheet of "Copia dei voti". It closes before saving or restoring: the messages are on the page.
  Future<void> _openCopy(BuildContext context) async {
    final personal = PersonalScope.of(context);
    final save = await showSpringBottomSheet<bool>(
      context: context,
      builder: (sheet) => SheetBody(
        title: tr.votesCopy,
        children: [
          Text(
            personal.linked
                ? tr.votesPrivateAccount(onThisDevice)
                : tr.votesPrivate(onThisDevice),
            style: CnvText.body,
          ),
          Text(
            kIsWeb
                ? tr.copyWhyWeb
                : tr.copyWhyPhone,
            style: CnvText.body,
          ),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => Navigator.of(sheet).pop(true),
                  icon: const Icon(Icons.save_outlined, size: 19),
                  label: Text(tr.save),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => Navigator.of(sheet).pop(false),
                  icon: const Icon(Icons.history, size: 19),
                  label: Text(tr.restore),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (save == null || !context.mounted) return;
    await (save ? saveVotesCopy(context, personal, store.now) : _restoreCopy(context, personal));
  }

  Future<void> _restoreCopy(BuildContext context, PersonalStore personal) async {
    final FilePickerResult? picked;
    try {
      picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['json'], withData: true);
    } catch (err) {
      if (context.mounted) say(context, tr.cantOpenFiles(err));
      return;
    }
    final bytes = picked?.files.single.bytes;
    if (bytes == null || !context.mounted) return;
    final text = utf8.decode(bytes, allowMalformed: true);
    final count = PersonalStore.votesIn(text);
    if (count < 0) {
      say(context, tr.notVotesCopy);
      return;
    }
    final ok = await askConfirm(
      context,
      title: tr.restoreAsk,
      text: tr.restoreText(count, personal.votesById.length, onThisDevice),
      confirm: tr.restore,
    );
    if (!ok) return;
    try {
      final restored = await personal.importJson(text);
      final merged = store.data?.merged;
      if (merged != null && merged.isNotEmpty) await personal.applyMerges(merged);
      if (personal.saveFailed) {
        if (context.mounted) say(context, tr.restoredNotSaved(onThisDevice));
        return;
      }
      if (context.mounted) say(context, tr.restored(restored));
    } on FormatException catch (err) {
      if (context.mounted) say(context, err.message);
    }
  }
}

/// A dot of colour, to show a theme.
class _Dot extends StatelessWidget {
  const _Dot(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) =>
      Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
}

/// "Colori": the themes to pick from, each drawn with its own colours. Only on this device.
class ThemeSheet extends StatelessWidget {
  const ThemeSheet({super.key});

  static String get _iconNote => kIsWeb
      ? tr.iconNoteWeb
      : defaultTargetPlatform == TargetPlatform.android
      ? tr.iconNotePhone
      : '';

  @override
  Widget build(BuildContext context) {
    final choice = ThemeScope.of(context);
    // Picking one builds the whole app again (main.dart), so the sheet closes by itself
    return SheetBody(
      title: tr.colours,
      children: [
        Text(
          tr.coloursOnlyHere(onThisDevice, _iconNote).trim(),
          style: CnvText.body.copyWith(color: CnvColors.textMuted),
        ),
        SegmentedButton<Look>(
          showSelectedIcon: false,
          style: ButtonStyle(
            minimumSize: const WidgetStatePropertyAll(Size(0, CnvSizes.touchTarget)),
            side: WidgetStatePropertyAll(BorderSide(color: CnvColors.border)),
            padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 6)),
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(CnvSizes.buttonRadius)),
            ),
            backgroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected) ? CnvColors.accent : CnvColors.surface2,
            ),
            foregroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected) ? CnvColors.onAccent : CnvColors.text,
            ),
          ),
          segments: [
            ButtonSegment(value: Look.phone, label: Text(tr.lookPhone)),
            ButtonSegment(value: Look.light, label: Text(tr.lookLight)),
            ButtonSegment(value: Look.dark, label: Text(tr.lookDark)),
          ],
          selected: {choice.look},
          onSelectionChanged: (picked) => choice.chooseLook(picked.first),
        ),
        LayoutBuilder(
          builder: (context, box) {
            const space = 8.0;
            // Four in a row when there is room, otherwise two
            final perRow = box.maxWidth >= 4 * 84 + 3 * space ? 4 : 2;
            final width = (box.maxWidth - (perRow - 1) * space) / perRow;
            return Wrap(
              spacing: space,
              runSpacing: space,
              children: [
                for (final p in choice.all)
                  SizedBox(
                    width: width,
                    child: _ThemeSample(
                      palette: p,
                      chosen: p.id == choice.palette.id,
                      onTap: () => choice.choose(p.id),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// One theme: a small page in its colours (a card, a time, the three votes) and its name.
class _ThemeSample extends StatelessWidget {
  const _ThemeSample({required this.palette, required this.chosen, required this.onTap});

  final CnvPalette palette;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Semantics(
      button: true,
      selected: chosen,
      label: tr.themeLabel(p.label),
      excludeSemantics: true,
      child: Material(
        color: p.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CnvSizes.buttonRadius),
          side: BorderSide(color: chosen ? CnvColors.accent : p.border, width: chosen ? 2.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(8)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(6)),
                            child: Text('21:30', style: CnvText.number.copyWith(fontSize: 16, color: p.accent)),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              _Dot(p.accent),
                              const SizedBox(width: 4),
                              _Dot(p.yellow),
                              const SizedBox(width: 4),
                              _Dot(p.green),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Four in a row on a phone: a long name gets a little smaller instead of being cut
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(p.label, style: CnvText.body.copyWith(color: p.text, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
              // In the corner: four in a row leave no room beside the name
              if (chosen)
                Positioned(top: 3, right: 3, child: Icon(Icons.check_circle, size: 18, color: p.accent)),
            ],
          ),
        ),
      ),
    );
  }
}
