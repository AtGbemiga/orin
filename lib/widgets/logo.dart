import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

class YorubaLogoPainter extends CustomPainter {
  // Aso-Oke inspired palette
  static const Color indigo = Color(0xFF1B1B4B);
  static const Color deepIndigo = Color(0xFF0D0D2B);
  static const Color gold = Color(0xFFD4AF37);
  static const Color terracotta = Color(0xFFC0562B);
  static const Color cream = Color(0xFFF5E6C8);
  static const Color green = Color(0xFF2E7D32);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    _drawBackgroundCircle(canvas, center, radius);
    _drawAdireRings(canvas, center, radius);
    _drawBeadRing(canvas, center, radius);
    _drawTalkingDrum(canvas, center, radius);
    _drawSoundWaves(canvas, center, radius);
    _drawIfaPattern(canvas, center, radius);
  }

  /// Outer circle with radial gradient - deep indigo to indigo
  void _drawBackgroundCircle(Canvas canvas, Offset center, double radius) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [indigo, deepIndigo],
        stops: const [0.4, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawCircle(center, radius - 4, paint);

    // Gold border ring
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = gold;
    canvas.drawCircle(center, radius - 4, borderPaint);
  }

  /// Adire-inspired concentric rings with dashes
  void _drawAdireRings(Canvas canvas, Offset center, double radius) {
    final dashPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = cream.withValues(alpha: 0.5);

    _drawDashedCircle(canvas, center, radius * 0.88, dashPaint, 40, 8);

    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = terracotta.withValues(alpha: 0.7);
    canvas.drawCircle(center, radius * 0.78, ringPaint);
  }

  /// Beadwork ring - Yoruba bead colors alternating
  void _drawBeadRing(Canvas canvas, Offset center, double radius) {
    const beadCount = 24;
    final beadRadius = radius * 0.035;
    final ringRadius = radius * 0.70;

    final colors = [gold, terracotta, cream, green];

    for (int i = 0; i < beadCount; i++) {
      final angle = (i / beadCount) * 2 * math.pi - math.pi / 2;
      final pos = Offset(
        center.dx + ringRadius * math.cos(angle),
        center.dy + ringRadius * math.sin(angle),
      );
      final beadPaint = Paint()..color = colors[i % colors.length];
      canvas.drawCircle(pos, beadRadius, beadPaint);

      // Bead highlight
      final highlight = Paint()..color = Colors.white.withValues(alpha: 0.4);
      canvas.drawCircle(
        Offset(pos.dx - beadRadius * 0.3, pos.dy - beadRadius * 0.3),
        beadRadius * 0.3,
        highlight,
      );
    }
  }

  /// Talking Drum (Gangan) - iconic Yoruba instrument
  void _drawTalkingDrum(Canvas canvas, Offset center, double radius) {
    final drumPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [cream, gold, terracotta],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 0.5));

    // Hourglass drum shape using Path
    final path = Path();
    final w = radius * 0.30; // half-width at widest
    final h = radius * 0.45; // half-height
    final waist = radius * 0.10; // waist half-width

    path.moveTo(center.dx - w, center.dy - h);
    // Top curve down to waist
    path.quadraticBezierTo(
      center.dx - w * 1.1,
      center.dy - h * 0.4,
      center.dx - waist,
      center.dy,
    );
    path.quadraticBezierTo(
      center.dx - w * 1.1,
      center.dy + h * 0.4,
      center.dx - w,
      center.dy + h,
    );
    // Bottom edge
    path.lineTo(center.dx + w, center.dy + h);
    path.quadraticBezierTo(
      center.dx + w * 1.1,
      center.dy + h * 0.4,
      center.dx + waist,
      center.dy,
    );
    path.quadraticBezierTo(
      center.dx + w * 1.1,
      center.dy - h * 0.4,
      center.dx + w,
      center.dy - h,
    );
    path.close();

    canvas.drawPath(path, drumPaint);

    // Drum tension cords (vertical lines)
    final cordPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = deepIndigo.withValues(alpha: 0.6);

    for (double x = -w * 0.8; x <= w * 0.8; x += w * 0.4) {
      canvas.drawLine(
        Offset(center.dx + x, center.dy - h * 0.95),
        Offset(center.dx + x * 0.4, center.dy + h * 0.95),
        cordPaint,
      );
    }

    // Drum skin (top & bottom)
    final skinPaint = Paint()..color = cream;
    final skinRect = Rect.fromCenter(
      center: Offset(center.dx, center.dy - h),
      width: w * 2,
      height: radius * 0.06,
    );
    canvas.drawOval(skinRect, skinPaint);

    final bottomSkinRect = Rect.fromCenter(
      center: Offset(center.dx, center.dy + h),
      width: w * 2,
      height: radius * 0.06,
    );
    canvas.drawOval(bottomSkinRect, skinPaint);

    // Drum outline
    final outlinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = deepIndigo;
    canvas.drawPath(path, outlinePaint);
  }

  /// Sound waves emanating from drum - music element
  void _drawSoundWaves(Canvas canvas, Offset center, double radius) {
    final wavePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..color = gold;

    // Left waves
    for (int i = 1; i <= 3; i++) {
      final r = radius * (0.42 + i * 0.07);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        math.pi * 0.75,
        math.pi * 0.25,
        false,
        wavePaint..color = gold.withValues(alpha: 1.0 - i * 0.25),
      );
    }

    // Right waves
    for (int i = 1; i <= 3; i++) {
      final r = radius * (0.42 + i * 0.07);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        math.pi * 0.0,
        math.pi * 0.25,
        false,
        wavePaint..color = gold.withValues(alpha: 1.0 - i * 0.25),
      );
    }
  }

  /// Ifá divination pattern - 4x4 dots in corners (Odu inspired)
  void _drawIfaPattern(Canvas canvas, Offset center, double radius) {
    final dotPaint = Paint()..color = cream.withValues(alpha: 0.8);
    final dotRadius = radius * 0.018;
    final offset = radius * 0.55;
    final spacing = radius * 0.06;

    final corners = [
      Offset(center.dx - offset, center.dy - offset),
      Offset(center.dx + offset, center.dy - offset),
      Offset(center.dx - offset, center.dy + offset),
      Offset(center.dx + offset, center.dy + offset),
    ];

    for (final corner in corners) {
      for (int i = 0; i < 2; i++) {
        for (int j = 0; j < 2; j++) {
          canvas.drawCircle(
            Offset(
              corner.dx + (i - 0.5) * spacing,
              corner.dy + (j - 0.5) * spacing,
            ),
            dotRadius,
            dotPaint,
          );
        }
      }
    }
  }

  /// Helper: draws a dashed circle
  void _drawDashedCircle(Canvas canvas, Offset center, double radius,
      Paint paint, int dashCount, double dashLength) {
    final circumference = 2 * math.pi * radius;
    final dashAngle = (dashLength / circumference) * 2 * math.pi;
    final gapAngle = (2 * math.pi / dashCount) - dashAngle;

    for (int i = 0; i < dashCount; i++) {
      final startAngle = i * (dashAngle + gapAngle);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        dashAngle,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

Future<void> exportLogo() async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  YorubaLogoPainter().paint(canvas, const Size(1024, 1024));
  final picture = recorder.endRecording();
  final image = await picture.toImage(1024, 1024);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File('logo_1024.png').writeAsBytesSync(bytes!.buffer.asUint8List());
}
