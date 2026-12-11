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
