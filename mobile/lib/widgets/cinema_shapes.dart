import 'package:flutter/material.dart';

/// A ticket torn from the roll: rounded corners and a half-circle notch on the left and right sides.
/// Used for the counts of the votes in Profilo, later also for the times of the shows.
class TicketBorder extends ShapeBorder {
  const TicketBorder({this.radius = 12, this.notch = 6, this.side = BorderSide.none});

  final double radius;
  final double notch; // radius of the side notches
  final BorderSide side; // drawn along the edge, notches included

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect, textDirection: textDirection);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final card = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    final y = rect.center.dy;
    final holes = Path()
      ..addOval(Rect.fromCircle(center: Offset(rect.left, y), radius: notch))
      ..addOval(Rect.fromCircle(center: Offset(rect.right, y), radius: notch));
    return Path.combine(PathOperation.difference, card, holes);
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none || side.width == 0) return;
    canvas.drawPath(getOuterPath(rect.deflate(side.width / 2)), side.toPaint());
  }

  @override
  ShapeBorder scale(double t) => TicketBorder(radius: radius * t, notch: notch * t, side: side.scale(t));
}

/// A cinema sign: the name in big letters in a frame with bulbs above and below. The bulbs light
/// up one after the other when the page opens, then stay on (no blinking: it would tire).
class MarqueeSign extends StatefulWidget {
  const MarqueeSign({super.key, required this.text, this.color = const Color(0xFFD9A64E)});

  final String text;
  final Color color;

  @override
  State<MarqueeSign> createState() => _MarqueeSignState();
}

class _MarqueeSignState extends State<MarqueeSign> with SingleTickerProviderStateMixin {
  late final _light = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _light.value = 1;
    } else if (!_light.isAnimating && _light.value == 0) {
      _light.forward();
    }
  }

  @override
  void dispose() {
    _light.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      label: widget.text,
      excludeSemantics: true,
      child: CustomPaint(
        foregroundPainter: _Bulbs(_light, widget.color),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
          decoration: BoxDecoration(
            border: Border.all(color: widget.color, width: 2),
            borderRadius: BorderRadius.circular(10),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              widget.text.toUpperCase(),
              style: const TextStyle(
                fontFamily: 'Big Shoulders Display',
                fontWeight: FontWeight.w800,
                fontSize: 44,
                height: 1,
                letterSpacing: 1.5,
                color: Color(0xFFF0E0C0),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Bulbs extends CustomPainter {
  _Bulbs(this.light, this.color) : super(repaint: light);

  final Animation<double> light;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const step = 16.0, r = 3.0;
    final count = ((size.width - 16) / step).floor();
    if (count < 1) return;
    final first = (size.width - (count - 1) * step) / 2;
    for (var i = 0; i < count; i++) {
      // Each bulb turns on a little after the one on its left
      final t = ((light.value * (count + 4) - i) / 4).clamp(0.0, 1.0);
      final paint = Paint()..color = Color.lerp(color.withValues(alpha: 0.18), color, t)!;
      final glow = Paint()
        ..color = color.withValues(alpha: 0.35 * t)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
      for (final y in [7.0, size.height - 7]) {
        final c = Offset(first + i * step, y);
        if (t > 0) canvas.drawCircle(c, r + 1.5, glow);
        canvas.drawCircle(c, r, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Bulbs old) => old.color != color;
}
