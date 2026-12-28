import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/schedule.dart';
import '../theme.dart';
import 'cinema_shapes.dart';
import '../l10n/tr.dart';

/// The next days with shows, to choose from. Five fit on the screen, the others scroll.
class DayRow extends StatelessWidget {
  const DayRow({
    super.key,
    required this.days,
    required this.today,
    required this.selected,
    required this.onSelected,
    this.margin = CnvSizes.pageMargin,
  });

  final List<String> days;
  final String today;
  final String selected;
  final ValueChanged<String> onSelected;
  final double margin; // left and right

  @override
  Widget build(BuildContext context) {
    const space = 6.0;
    return LayoutBuilder(
      builder: (context, box) {
        // A bit of the sixth shows that there are more
        final fit = days.length > 5 ? 5.3 : 5.0;
        final width = (box.maxWidth - 2 * margin - 4 * space) / fit;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          // The holes are part of what scrolls, as on a real strip
          child: CustomPaint(
            // On a light page black is too heavy: the strip takes the deep colour of the theme
            painter: CnvColors.light
                ? FilmStripPainter(Colors.white.withValues(alpha: 0.8), back: CnvColors.velvet)
                : FilmStripPainter(CnvColors.border),
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: box.maxWidth),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: margin, vertical: FilmStripPainter.edge),
                child: Row(
                  children: [
                    for (final d in days) ...[
                      if (d != days.first) const SizedBox(width: space),
                      _day(d, width),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _day(String d, double width) {
    final on = d == selected;
    final date = parseDay(d);
    // Beyond a week the number alone does not say which month
    final far = d.compareTo(addDays(today, 6)) > 0;
    final light = CnvColors.light;
    final color = light ? (on ? CnvColors.text : Colors.white) : (on ? CnvColors.background : CnvColors.text);
    final back = light
        ? (on ? Colors.white : Colors.black.withValues(alpha: 0.28))
        : (on ? CnvColors.text : CnvColors.surface);
    return Semantics(
      button: true,
      selected: on,
      label: d == today ? tr.today : '${capitalize(longWeekday(d))} ${longDate(d, today)}',
      excludeSemantics: true,
      onTap: () => onSelected(d),
      child: Material(
        color: back,
        borderRadius: BorderRadius.circular(4),
        child: InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: () => onSelected(d),
          child: SizedBox(
            width: width,
            height: 56,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  d == today ? tr.today : capitalize(shortWeekday(d)),
                  style: CnvText.small.copyWith(fontWeight: FontWeight.w600, color: color),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown, // on a narrow phone
                  child: Text(
                    far ? '${date.day}/${date.month}' : '${date.day}',
                    style: CnvText.dayNumber.copyWith(color: color),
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
