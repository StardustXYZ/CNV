import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';
import '../l10n/tr.dart';

/// A clapperboard. [open] is how far the stick is lifted: 0 closed, 1 wide open.
class Clapper extends StatelessWidget {
  const Clapper({super.key, required this.size, required this.color, this.open = const AlwaysStoppedAnimation(0.47)});

  final double size;
  final Color color;
  final Animation<double> open;

  @override
  Widget build(BuildContext context) =>
      ExcludeSemantics(child: CustomPaint(size: Size.square(size), painter: _ClapperPainter(open, color)));
}

class _ClapperPainter extends CustomPainter {
  _ClapperPainter(this.open, this.color) : super(repaint: open);

  final Animation<double> open;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    canvas.scale(size.width / 24, size.height / 24); // drawn on a 24 x 24 board
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(2, 10, 20, 12), const Radius.circular(2)), paint);
    // The stick, with two slanted stripes left empty, turns on the hinge at its left end
    canvas.translate(2, 9);
    canvas.rotate(-open.value * math.pi / 6);
    canvas.translate(-2, -9);
    final stick = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(const Rect.fromLTWH(2, 4, 20, 5));
    for (final x in [5.0, 12.0]) {
      stick.addPolygon([Offset(x, 4), Offset(x + 3, 9), Offset(x + 6, 9), Offset(x + 3, 4)], true);
    }
    canvas.drawPath(stick, paint);
  }

  @override
  bool shouldRepaint(_ClapperPainter old) => old.open != open || old.color != color;
}

/// "Esce oggi" with the clapperboard, on the card of a film that opens today.
class OutTodayBadge extends StatelessWidget {
  const OutTodayBadge({super.key});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: CnvColors.accent, borderRadius: BorderRadius.circular(6)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Clapper(size: 15, color: CnvColors.onAccent),
            const SizedBox(width: 6),
            Text(tr.outToday, style: CnvText.secondary.copyWith(color: CnvColors.onAccent, fontWeight: FontWeight.w600)),
          ],
        ),
      );
}

/// Pull down to refresh, with a clapperboard in place of the circle: the page goes down, the stick
/// opens with the finger and claps until the fresh data is here.
class ClapRefresh extends StatefulWidget {
  const ClapRefresh({super.key, required this.onRefresh, required this.child});

  final RefreshCallback onRefresh;
  final Widget child;

  @override
  State<ClapRefresh> createState() => _ClapRefreshState();
}

class _ClapRefreshState extends State<ClapRefresh> with TickerProviderStateMixin {
  static const _space = 84.0; // above the page while it refreshes
  static const _reach = 6.0; // RefreshIndicator starts from a pull of a sixth of the page

  late final _room = AnimationController(vsync: this, duration: const Duration(milliseconds: 200));
  late final _clap = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
  late final _beat = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 45),
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 10),
    TweenSequenceItem(tween: ConstantTween(0), weight: 45),
  ]).animate(_clap);

  double _pulled = 0;
  bool _dragging = false;
  bool _working = false;

  void _onStatus(RefreshIndicatorStatus? status) {
    switch (status) {
      case RefreshIndicatorStatus.drag:
        _dragging = true;
        _pulled = 0;
      case RefreshIndicatorStatus.snap || RefreshIndicatorStatus.refresh:
        if (_working) return;
        _dragging = false;
        setState(() => _working = true);
        _room.animateTo(1);
        if (!MediaQuery.disableAnimationsOf(context)) _clap.repeat();
      case RefreshIndicatorStatus.done || RefreshIndicatorStatus.canceled || null:
        _dragging = false;
        _clap.stop();
        _room.animateTo(0).whenCompleteOrCancel(() {
          if (mounted && !_dragging && _room.value == 0) setState(() => _working = false);
        });
      case RefreshIndicatorStatus.armed:
        break;
    }
  }

  bool _onScroll(ScrollNotification scroll) {
    if (!_dragging || scroll.depth != 0) return false;
    final by = switch (scroll) {
      OverscrollNotification(:final overscroll) => -overscroll,
      ScrollUpdateNotification(:final scrollDelta?) => -scrollDelta,
      _ => 0.0,
    };
    if (by != 0) {
      _pulled = math.max(0, _pulled + by);
      _room.value = (_pulled * _reach / scroll.metrics.viewportDimension).clamp(0.0, 1.0);
    }
    return false;
  }

  @override
  void dispose() {
    _room.dispose();
    _clap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizeTransition(
          sizeFactor: _room,
          axisAlignment: 1, // it comes down from the top
          child: SizedBox(
            height: _space,
            width: double.infinity,
            child: Center(child: Clapper(size: 44, color: CnvColors.accent, open: _working ? _beat : _room)),
          ),
        ),
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: RefreshIndicator.noSpinner(
              onRefresh: widget.onRefresh,
              onStatusChange: _onStatus,
              child: widget.child,
            ),
          ),
        ),
      ],
    );
  }
}

/// The count of an old film leader: 3, 2, 1 in a circle swept by the second hand, then again.
class FilmLeader extends StatefulWidget {
  const FilmLeader({super.key, this.size = 150});

  final double size;

  @override
  State<FilmLeader> createState() => _FilmLeaderState();
}

class _FilmLeaderState extends State<FilmLeader> with SingleTickerProviderStateMixin {
  late final _count = AnimationController(vsync: this, duration: const Duration(seconds: 3));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _count.value = 0;
    } else if (!_count.isAnimating) {
      _count.repeat();
    }
  }

  @override
  void dispose() {
    _count.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _LeaderPainter(
          _count,
          ring: CnvColors.textMuted,
          cross: CnvColors.border,
          sweep: CnvColors.accent.withValues(alpha: 0.38),
        ),
        child: SizedBox.square(
          dimension: widget.size,
          child: Center(
            child: AnimatedBuilder(
              animation: _count,
              builder: (context, _) => Text(
                '${3 - (_count.value * 3).floor().clamp(0, 2)}',
                textScaler: TextScaler.noScaling,
                style: CnvText.pageTitle.copyWith(fontSize: widget.size * 0.56, color: CnvColors.text),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LeaderPainter extends CustomPainter {
  _LeaderPainter(this.count, {required this.ring, required this.cross, required this.sweep}) : super(repaint: count);

  final Animation<double> count;
  final Color ring, cross, sweep;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 1.5;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      (count.value * 3) % 1 * 2 * math.pi,
      true,
      Paint()..color = sweep,
    );
    final line = Paint()..color = cross;
    canvas.drawLine(c - Offset(r, 0), c + Offset(r, 0), line);
    canvas.drawLine(c - Offset(0, r), c + Offset(0, r), line);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = ring
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_LeaderPainter old) => old.ring != ring || old.cross != cross || old.sweep != sweep;
}

/// The curtain in front of the app when it starts: it opens in 0.8 seconds, then [onOpen].
class OpeningCurtain extends StatefulWidget {
  const OpeningCurtain({super.key, required this.onOpen});

  final VoidCallback onOpen;

  @override
  State<OpeningCurtain> createState() => _OpeningCurtainState();
}

class _OpeningCurtainState extends State<OpeningCurtain> with SingleTickerProviderStateMixin {
  late final _open = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
  late final _eased = CurvedAnimation(parent: _open, curve: Curves.easeInOut);

  @override
  void initState() {
    super.initState();
    _open.addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onOpen();
    });
    // From the first frame on the screen, not while the app is still being prepared
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        widget.onOpen();
      } else {
        unawaited(_open.forward());
      }
    });
  }

  @override
  void dispose() {
    _eased.dispose();
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? const SizedBox.shrink()
      : IgnorePointer(
          child: ExcludeSemantics(
            child: CustomPaint(size: Size.infinite, painter: _CurtainPainter(_eased, CnvColors.velvet)),
          ),
        );
}

class _CurtainPainter extends CustomPainter {
  _CurtainPainter(this.open, this.color) : super(repaint: open);

  final Animation<double> open;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final half = size.width * 0.505; // the two halves overlap a little in the middle
    final fold = Color.lerp(color, Colors.black, 0.28)!;
    final cloth = Paint()
      ..shader = LinearGradient(
        colors: [color, color, fold, fold, color],
        stops: const [0, 0.5, 0.69, 0.81, 1],
        tileMode: TileMode.repeated,
      ).createShader(const Rect.fromLTWH(0, 0, 32, 1));
    for (final right in [false, true]) {
      canvas.save();
      if (right) {
        canvas.translate(size.width, 0);
        canvas.scale(-1, 1);
      }
      canvas.scale(1 - open.value, 1); // each half gathers on its side
      canvas.drawRect(Rect.fromLTWH(0, 0, half, size.height), cloth);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CurtainPainter old) => old.color != color;
}
