import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// A ticket torn from the roll: rounded corners and a half-circle notch on the left and right sides.
/// Used for the times of the shows and, with the notches higher, for the ticket of Profilo.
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
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => outline(rect, rect.center.dy);

  /// The ticket with its notches at the height [y].
  Path outline(Rect rect, double y) {
    // Drawn edge by edge, notches as arcs going inside (combining paths is not reliable in the browser)
    final r = Radius.circular(radius);
    final n = Radius.circular(notch);
    return Path()
      ..moveTo(rect.left + radius, rect.top)
      ..lineTo(rect.right - radius, rect.top)
      ..arcToPoint(Offset(rect.right, rect.top + radius), radius: r)
      ..lineTo(rect.right, y - notch)
      ..arcToPoint(Offset(rect.right, y + notch), radius: n, clockwise: false)
      ..lineTo(rect.right, rect.bottom - radius)
      ..arcToPoint(Offset(rect.right - radius, rect.bottom), radius: r)
      ..lineTo(rect.left + radius, rect.bottom)
      ..arcToPoint(Offset(rect.left, rect.bottom - radius), radius: r)
      ..lineTo(rect.left, y + notch)
      ..arcToPoint(Offset(rect.left, y - notch), radius: n, clockwise: false)
      ..lineTo(rect.left, rect.top + radius)
      ..arcToPoint(Offset(rect.left + radius, rect.top), radius: r)
      ..close();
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
  const MarqueeSign({super.key, required this.text});

  final String text;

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
        foregroundPainter: _Bulbs(_light, CnvColors.yellow),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
          decoration: BoxDecoration(
            border: Border.all(color: CnvColors.yellow, width: 2),
            borderRadius: BorderRadius.circular(10),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              widget.text.toUpperCase(),
              style: TextStyle(
                fontFamily: 'Big Shoulders Display',
                fontWeight: FontWeight.w800,
                fontSize: 44,
                height: 1,
                letterSpacing: 1.5,
                color: CnvColors.text,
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

/// A strip of film: black, with the holes above and below. What goes on it leaves [edge] free.
class FilmStripPainter extends CustomPainter {
  const FilmStripPainter(this.color);

  static const edge = 15.0;
  final Color color; // of the holes

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.black);
    final hole = Paint()..color = color;
    for (var x = 7.0; x < size.width; x += 17) {
      for (final y in [4.0, size.height - 11]) {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, 10, 7), const Radius.circular(1.5)), hole);
      }
    }
  }

  @override
  bool shouldRepaint(FilmStripPainter old) => old.color != color;
}

/// The light of a projector behind the poster of a film: still, from above, and gone before the
/// text under it. The measures are those of the approved drawing, from the corner of the poster.
class ProjectorBeam extends CustomPainter {
  const ProjectorBeam(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const top = -109.0, bottom = 231.0;
    final light = Path()
      ..addPolygon(const [Offset(84, top), Offset(108, top), Offset(192, bottom), Offset(0, bottom)], true);
    canvas.drawPath(
      light,
      Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5)
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.3), color.withValues(alpha: 0)],
          stops: const [0, 0.88],
        ).createShader(const Rect.fromLTRB(0, top, 192, bottom)),
    );
  }

  @override
  bool shouldRepaint(ProjectorBeam old) => old.color != color;
}

/// A film reel, on the empty pages: the round case with five holes and the hub.
class FilmReel extends StatelessWidget {
  const FilmReel({super.key});

  @override
  Widget build(BuildContext context) =>
      ExcludeSemantics(child: CustomPaint(size: const Size.square(72), painter: _ReelPainter(CnvColors.textMuted)));
}

class _ReelPainter extends CustomPainter {
  const _ReelPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    // Even-odd: the circles inside the case are holes (also in the browser, where combining paths is not reliable)
    final reel = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: c, radius: r))
      ..addOval(Rect.fromCircle(center: c, radius: r * 0.12)); // the hole of the hub
    for (var i = 0; i < 5; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / 5;
      reel.addOval(Rect.fromCircle(center: c + Offset(math.cos(a), math.sin(a)) * r * 0.55, radius: r * 0.22));
    }
    canvas.drawPath(reel, Paint()..color = color.withValues(alpha: 0.35));
    // The rim and the hub ring, a little brighter
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.06;
    canvas.drawCircle(c, r - line.strokeWidth / 2, line);
    canvas.drawCircle(c, r * 0.2, line);
  }

  @override
  bool shouldRepaint(_ReelPainter old) => old.color != color;
}
