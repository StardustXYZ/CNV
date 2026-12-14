import 'package:flutter/material.dart';

/// A ticket torn from the roll: rounded corners and a half-circle notch on the left and right sides.
/// Used for the counts of the votes in Profilo, later also for the times of the shows.
class TicketBorder extends ShapeBorder {
  const TicketBorder({this.radius = 12, this.notch = 6});

  final double radius;
  final double notch; // radius of the side notches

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
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => TicketBorder(radius: radius * t, notch: notch * t);
}
