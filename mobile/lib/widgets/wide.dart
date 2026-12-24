import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// From this width (a browser on a PC) the app uses the whole screen: the menu goes up
/// into the header and the pages are in two columns.
const wideFrom = 900.0;

/// The widest the content of a page gets, in the middle of the screen.
const wideMaxWidth = 1200.0;

bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= wideFrom;

/// The margin at the sides of a page of text or of a form: on a wide screen it keeps the
/// content in the middle, no wider than [maxWidth].
double sideMargin(BuildContext context, double maxWidth) => isWide(context)
    ? math.max(CnvSizes.pageMargin, (MediaQuery.sizeOf(context).width - maxWidth) / 2)
    : CnvSizes.pageMargin;

/// The two columns of a page on a wide screen: [side] on the left, [main] on the right, both
/// starting at the top. The whole page scrolls together.
class WideColumns extends StatelessWidget {
  const WideColumns({super.key, required this.side, required this.main, this.sideWidth = 300, this.controller});

  final List<Widget> side;
  final List<Widget> main;
  final double? sideWidth; // null: the two columns are the same width
  final ScrollController? controller;

  static const gap = 16.0; // between one part and the next, in a column

  static Widget _column(List<Widget> parts) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final p in parts) Padding(padding: const EdgeInsets.only(bottom: gap), child: p),
        ],
      );

  @override
  Widget build(BuildContext context) {
    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(40, 28, 40, 48),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: wideMaxWidth - 80),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (sideWidth case final w?) SizedBox(width: w, child: _column(side)) else Expanded(child: _column(side)),
                const SizedBox(width: 32),
                Expanded(child: _column(main)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A page in one column on a wide screen (an empty page, for example): in the middle, with the margins
/// of the two-column pages.
class WidePage extends StatelessWidget {
  const WidePage({super.key, required this.children, this.controller});

  final List<Widget> children;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(40, 28, 40, 48),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: wideMaxWidth - 80),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ),
      ],
    );
  }
}

/// Cards side by side, two for each row when there is room for them (at least [minWidth] each).
class CardGrid extends StatelessWidget {
  const CardGrid({super.key, required this.children, this.minWidth = 320});

  final List<Widget> children;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    const space = WideColumns.gap;
    return LayoutBuilder(
      builder: (context, box) {
        final two = box.maxWidth >= 2 * minWidth + space;
        final width = two ? (box.maxWidth - space) / 2 : box.maxWidth;
        return Wrap(
          spacing: space,
          runSpacing: space,
          children: [for (final c in children) SizedBox(width: width, child: c)],
        );
      },
    );
  }
}

/// The menu of the pages in the header, on a wide screen: the open page is red and underlined.
class WideTabs extends StatelessWidget {
  const WideTabs({super.key, required this.labels, required this.current, required this.onTap});

  final List<String> labels;
  final int current;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Semantics(
            selected: i == current,
            button: true,
            child: InkWell(
              onTap: () => onTap(i),
              child: Container(
                height: CnvSizes.touchTarget,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(width: 3, color: i == current ? CnvColors.accent : Colors.transparent),
                  ),
                ),
                child: Text(
                  labels[i],
                  style: CnvText.body.copyWith(
                    fontWeight: i == current ? FontWeight.w700 : FontWeight.w500,
                    color: i == current ? CnvColors.accent : CnvColors.textMuted,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
