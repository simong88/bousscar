import 'dart:math';

import 'package:flutter/material.dart';

import 'theme.dart';

/// Le cadran : la rose des vents tourne, le repère du haut reste fixe.
class CompassDial extends StatelessWidget {
  const CompassDial({required this.heading, this.treasureAngle, super.key});

  /// Cap affiché en haut du cadran, en degrés. Null : capteur muet.
  final double? heading;

  /// Direction du trésor par rapport au haut de l'écran, en degrés.
  final double? treasureAngle;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: CustomPaint(
      painter: _DialPainter(
        heading: heading,
        treasureAngle: treasureAngle,
        colors: CompassColors.of(context),
        textStyle: Theme.of(context).textTheme.titleLarge!,
      ),
    ),
  );
}

class _DialPainter extends CustomPainter {
  _DialPainter({
    required this.heading,
    required this.treasureAngle,
    required this.colors,
    required this.textStyle,
  });

  final double? heading;
  final double? treasureAngle;
  final CompassColors colors;
  final TextStyle textStyle;

  static const _letters = {0: 'N', 90: 'E', 180: 'S', 270: 'O'};

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.width / 2;
    canvas.translate(radius, radius);
    // Le cadran laisse en haut la place du repère fixe.
    final r = radius * 0.93;

    canvas
      ..drawCircle(Offset.zero, r, Paint()..color = colors.dial)
      ..drawCircle(
        Offset.zero,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.012
          ..color = colors.faint.withValues(alpha: 0.5),
      );

    canvas.save();
    canvas.rotate(-(heading ?? 0) * pi / 180);
    _paintRose(canvas, r);
    if (treasureAngle == null) _paintNeedle(canvas, r);
    canvas.restore();

    if (treasureAngle case final angle?) {
      canvas.save();
      canvas.rotate(angle * pi / 180);
      _paintTreasureArrow(canvas, r);
      canvas.restore();
    }

    // Repère fixe : la direction vers laquelle pointe le téléphone.
    canvas.drawPath(
      Path()
        ..moveTo(0, -r * 0.95)
        ..lineTo(-r * 0.055, -radius)
        ..lineTo(r * 0.055, -radius)
        ..close(),
      Paint()..color = colors.ink,
    );
  }

  void _paintRose(Canvas canvas, double r) {
    for (var degrees = 0; degrees < 360; degrees += 5) {
      final major = degrees % 30 == 0;
      canvas.save();
      canvas.rotate(degrees * pi / 180);
      canvas.drawLine(
        Offset(0, -r * 0.93),
        Offset(0, -r * (major ? 0.85 : 0.89)),
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = r * (major ? 0.014 : 0.008)
          ..color = degrees == 0
              ? colors.north
              : major
              ? colors.ink
              : colors.faint,
      );
      canvas.restore();
      if (!major) continue;

      final letter = _letters[degrees];
      final text = TextPainter(
        text: TextSpan(
          text: letter ?? '$degrees',
          style: textStyle.copyWith(
            fontSize: r * (letter == null ? 0.075 : 0.15),
            fontWeight: letter == null ? FontWeight.w400 : FontWeight.w700,
            color: degrees == 0
                ? colors.north
                : letter == null
                ? colors.faint
                : colors.ink,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.rotate(degrees * pi / 180);
      canvas.translate(0, -r * 0.74);
      text.paint(canvas, Offset(-text.width / 2, -text.height / 2));
      canvas.restore();
      text.dispose();
    }
  }

  void _paintNeedle(Canvas canvas, double r) {
    void half(double direction, Color color) => canvas.drawPath(
      Path()
        ..moveTo(0, -direction * r * 0.56)
        ..lineTo(-r * 0.075, 0)
        ..lineTo(r * 0.075, 0)
        ..close(),
      Paint()..color = color,
    );
    half(1, colors.north);
    half(-1, colors.faint);
    canvas.drawCircle(Offset.zero, r * 0.035, Paint()..color = colors.dial);
  }

  void _paintTreasureArrow(Canvas canvas, double r) {
    final paint = Paint()..color = colors.treasure;
    canvas
      ..drawPath(
        Path()
          ..moveTo(0, -r * 0.6)
          ..lineTo(-r * 0.27, r * 0.34)
          ..lineTo(0, r * 0.18)
          ..lineTo(r * 0.27, r * 0.34)
          ..close(),
        paint,
      )
      // Rappel sur la couronne, à lire avec les graduations.
      ..drawCircle(Offset(0, -r * 0.93), r * 0.04, paint);
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      heading != old.heading ||
      treasureAngle != old.treasureAngle ||
      colors != old.colors;
}
