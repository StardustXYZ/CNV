import 'package:flutter/material.dart';

import '../theme.dart';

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
          if (onFilters != null) ...[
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
        ],
      ),
    );
  }
}

/// A page without films: an icon, a line of text and one more to explain it.
class EmptyPage extends StatelessWidget {
  const EmptyPage({super.key, required this.icon, required this.text, this.detail});

  final IconData icon;
  final String text;
  final String? detail;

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
            child: Icon(icon, size: 30, color: CnvColors.textMuted),
          ),
          const SizedBox(height: 16),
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

/// A card of the Profilo page: the darker box with rounded corners that holds a part of it.
class ProfileCard extends StatelessWidget {
  const ProfileCard({super.key, required this.children, this.padding = const EdgeInsets.all(16), this.gap = 12});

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
  const ProfileRow({super.key, required this.icon, required this.title, this.subtitle, this.onTap});

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: CnvText.body.copyWith(fontWeight: FontWeight.w500)),
                    if (subtitle case final s?) Text(s, style: CnvText.secondary),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, size: 18, color: CnvColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
