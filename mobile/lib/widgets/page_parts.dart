import 'package:flutter/material.dart';

import '../theme.dart';
import 'cinema_shapes.dart';
import '../l10n/tr.dart';

/// The search by title, with the button of the filters when there are some.
class TitleSearchBar extends StatelessWidget {
  const TitleSearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
    this.filtersOn = false,
    this.filtersOpen = false,
    this.onFilters,
  });

  final TextEditingController controller;
  final bool filtersOn; // some filter is chosen
  final bool filtersOpen;
  final VoidCallback onChanged;
  final VoidCallback? onFilters;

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
          Icon(Icons.search, size: 20, color: CnvColors.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              textInputAction: TextInputAction.search,
              onChanged: (_) => onChanged(),
              style: CnvText.body,
              decoration: InputDecoration(
                hintText: tr.searchTitle,
                hintStyle: CnvText.body.copyWith(color: CnvColors.textMuted),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            IconButton(
              tooltip: tr.clear,
              icon: const Icon(Icons.close, size: 20),
              onPressed: () {
                controller.clear();
                onChanged();
              },
            ),
          if (onFilters != null) ...[
            SizedBox(height: 44, child: VerticalDivider(width: 1, color: CnvColors.border)),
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
                label: Text(tr.filters),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Two or more views of the same page side by side, with the open one lighter ("Elenco | Calendario").
class SegmentedChoice<T> extends StatelessWidget {
  const SegmentedChoice({super.key, required this.options, required this.value, required this.onChanged});

  final List<(T, String, int?)> options; // value, name and, when it helps, how many things it holds
  final T value;
  final ValueChanged<T> onChanged;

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
          for (final (option, label, count) in options)
            Expanded(
              child: Semantics(
                button: true,
                selected: option == value,
                child: Material(
                  color: option == value ? CnvColors.surface2 : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(9),
                    onTap: () => onChanged(option),
                    child: SizedBox(
                      height: CnvSizes.touchTarget,
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: CnvText.body.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: option == value ? CnvColors.text : CnvColors.textMuted,
                                ),
                              ),
                            ),
                            if (count != null) ...[
                              const SizedBox(width: 6),
                              Text('$count', style: CnvText.body.copyWith(color: CnvColors.textMuted)),
                            ],
                          ],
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

/// One row of a long list drawn as a single card. Each row is a widget of its own, so the page builds
/// only the ones on the screen.
class CardRow extends StatelessWidget {
  const CardRow({super.key, required this.index, required this.count, required this.child});

  final int index;
  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const round = Radius.circular(CnvSizes.cardRadius);
    final first = index == 0, last = index == count - 1;
    return Material(
      color: CnvColors.surface,
      borderRadius: BorderRadius.vertical(top: first ? round : Radius.zero, bottom: last ? round : Radius.zero),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!first) Divider(height: 1, thickness: 1, indent: 16, endIndent: 16, color: CnvColors.border),
          Padding(padding: const EdgeInsets.fromLTRB(16, 13, 16, 13), child: child),
        ],
      ),
    );
  }
}

/// A page without films: the film reel, a line of text and one more to explain it.
class EmptyPage extends StatelessWidget {
  const EmptyPage({super.key, required this.text, this.detail});

  final String text;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 72),
      child: Column(
        children: [
          const FilmReel(),
          const SizedBox(height: 20),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (detail case final d?) ...[
            const SizedBox(height: 16),
            Text(d, textAlign: TextAlign.center, style: CnvText.body.copyWith(color: CnvColors.textMuted)),
          ],
        ],
      ),
    );
  }
}

/// A card: the darker box with rounded corners that holds a part of a page.
class CnvCard extends StatelessWidget {
  const CnvCard({super.key, required this.children, this.padding = const EdgeInsets.all(16), this.gap = 12});

  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(color: CnvColors.surface, borderRadius: BorderRadius.circular(CnvSizes.cardRadius)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, c) in children.indexed) ...[if (i > 0) SizedBox(height: gap), c],
        ],
      ),
    );
  }
}

enum NoteTone { info, ok, warn }

/// A short message in a coloured box: working on it (grey), done (green) or a problem (yellow).
class StatusNote extends StatelessWidget {
  const StatusNote(this.text, {super.key, this.tone = NoteTone.info});

  final String text;
  final NoteTone tone;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (tone) {
      NoteTone.info => (Icons.sync, CnvColors.textMuted),
      NoteTone.ok => (Icons.check_circle_outline, CnvColors.green),
      NoteTone.warn => (Icons.warning_amber_rounded, CnvColors.yellow),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: tone == NoteTone.info ? CnvColors.surface : color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: CnvText.secondary.copyWith(color: CnvColors.text)),
          ),
        ],
      ),
    );
  }
}

/// A row of a list in a card: icon, title, maybe a line under it, and the arrow on the right.
class ProfileRow extends StatelessWidget {
  const ProfileRow({super.key, required this.icon, required this.title, this.subtitle, this.value, this.onTap});

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? value; // the choice made, before the arrow
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: CnvText.body.copyWith(fontWeight: FontWeight.w500)),
        if (subtitle case final s?) Text(s, style: CnvText.secondary),
      ],
    );
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(CnvSizes.cardRadius),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CnvSizes.buttonHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Icon(icon, size: 20, color: onTap == null ? CnvColors.textMuted : CnvColors.text),
              const SizedBox(width: 14),
              // A short title leaves the rest of the line to the value
              if (value != null && subtitle == null) words else Expanded(child: words),
              if (value case final v?) ...[
                const SizedBox(width: 10),
                // It fills the space left, so the arrow is at the edge as in the other rows
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    heightFactor: 1,
                    child: DefaultTextStyle.merge(style: CnvText.secondary, textAlign: TextAlign.end, child: v),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Icon(Icons.chevron_right, size: 18, color: CnvColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// A confirmation window as in the Locandina boards: big title, text, maybe a field, and the two
/// buttons side by side ("Annulla" in red text on the left, the action on the right).
class CnvDialog extends StatelessWidget {
  const CnvDialog({
    super.key,
    required this.title,
    required this.children,
    required this.confirm,
    required this.onConfirm,
    this.cancel,
    this.onCancel,
    this.danger = false,
  });

  final String title;
  final List<Widget> children;
  final String confirm;
  final VoidCallback onConfirm;
  final String? cancel; // "Annulla" when not given
  final VoidCallback? onCancel; // null: close the window
  final bool danger; // the action cannot be undone: bordered in red, with the warning sign

  @override
  Widget build(BuildContext context) {
    final action = danger
        ? OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: CnvColors.text,
              side: BorderSide(color: CnvColors.red, width: 1.5),
            ),
            onPressed: onConfirm,
            icon: Icon(Icons.warning_amber_rounded, size: 20, color: CnvColors.red),
            label: Text(confirm),
          )
        : FilledButton(onPressed: onConfirm, child: Text(confirm));
    return Dialog(
      backgroundColor: CnvColors.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: CnvSizes.pageMargin, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CnvSizes.dialogRadius),
        side: BorderSide(color: CnvColors.border),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(title.toUpperCase(), semanticsLabel: title, style: CnvText.filmTitle),
            ),
            for (final c in children) ...[const SizedBox(height: 12), c],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: CnvColors.accent,
                      minimumSize: const Size(0, CnvSizes.buttonHeight),
                      textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    onPressed: onCancel ?? () => Navigator.of(context).pop(),
                    child: Text(cancel ?? tr.cancel),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: action),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks to confirm an action with a [CnvDialog]: true only for the action button.
Future<bool> askConfirm(
  BuildContext context, {
  required String title,
  required String text,
  required String confirm,
  String? cancel,
  bool danger = false,
  Widget? extra, // under the text: something to do before answering
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => CnvDialog(
        title: title,
        confirm: confirm,
        cancel: cancel,
        danger: danger,
        onCancel: () => Navigator.of(dialog).pop(false),
        onConfirm: () => Navigator.of(dialog).pop(true),
        children: [Text(text, style: CnvText.body), ?extra],
      ),
    ) ==
    true;

/// A notification arrived with the app open: a box at the top with the bell, the first line in bold and the
/// rest under it. A tap closes it.
class NotificationNotice extends StatelessWidget {
  const NotificationNotice({super.key, required this.text, required this.onClose});

  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final lines = text.split('\n');
    final rest = lines.skip(1).join('\n').trim();
    return Semantics(
      liveRegion: true,
      button: true,
      hint: tr.tapToClose,
      child: Material(
        color: CnvColors.surface2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CnvSizes.cardRadius),
          side: BorderSide(color: CnvColors.yellow),
        ),
        elevation: 6,
        child: InkWell(
          onTap: onClose,
          borderRadius: BorderRadius.circular(CnvSizes.cardRadius),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Icon(Icons.notifications_outlined, color: CnvColors.yellow),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(lines.first, style: CnvText.body.copyWith(fontWeight: FontWeight.w700, color: CnvColors.text)),
                      if (rest.isNotEmpty) Text(rest, style: CnvText.secondary),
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

/// A group of rows in the settings, with its small name above.
class RowGroup extends StatelessWidget {
  const RowGroup({super.key, required this.title, required this.rows});

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 8),
          child: Semantics(
            header: true,
            child: Text(title, style: CnvText.secondary.copyWith(fontWeight: FontWeight.w600)),
          ),
        ),
        Material(
          color: CnvColors.surface,
          borderRadius: BorderRadius.circular(CnvSizes.cardRadius),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (i, r) in rows.indexed) ...[
                if (i > 0) Divider(height: 1, color: CnvColors.surface2),
                r,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// What a sheet of the settings holds: the big title and the content under it.
class SheetBody extends StatelessWidget {
  const SheetBody({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false, // the sheet never gets to the status bar
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(CnvSizes.pageMargin, 20, CnvSizes.pageMargin, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title.toUpperCase(), semanticsLabel: title, style: CnvText.filmTitle),
            for (final c in children) ...[const SizedBox(height: 14), c],
          ],
        ),
      ),
    );
  }
}
