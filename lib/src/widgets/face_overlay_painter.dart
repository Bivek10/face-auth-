import 'dart:math' as math;
import 'dart:ui' show Rect;

import 'package:flutter/material.dart';

import '../models/liveness_state.dart';

/// Paints a face-alignment oval guide and detection feedback over the camera preview.
///
/// The oval colour and label change based on the current [LivenessState]:
/// - [LivenessState.idle] / [LivenessState.detecting] → amber pulsing ring
/// - [LivenessState.livenessVerified] → green ring + checkmark
/// - [LivenessState.failed] → red ring
class FaceOverlayPainter extends CustomPainter {
  final LivenessState livenessState;

  /// Normalised face bounding box [0–1]; drawn separately from the oval guide.
  final Rect? faceBounds;

  /// Animation value (0.0–1.0) used to pulse the detecting ring.
  final double pulseValue;

  FaceOverlayPainter({
    required this.livenessState,
    this.faceBounds,
    this.pulseValue = 0.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    _drawDimBackground(canvas, size);
    _drawGuideOval(canvas, size);
    if (faceBounds != null) {
      _drawFaceBox(canvas, size);
    }
    if (livenessState == LivenessState.livenessVerified) {
      _drawCheckmark(canvas, size);
    }
  }

  /// Semi-transparent dark vignette outside the oval.
  void _drawDimBackground(Canvas canvas, Size size) {
    final ovalRect = _ovalRect(size);

    final path = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addOval(ovalRect)
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(
      path,
      Paint()..color = Colors.black.withAlpha(120),
    );
  }

  void _drawGuideOval(Canvas canvas, Size size) {
    final ovalRect = _ovalRect(size);
    final color = _ringColor();
    final strokeWidth = 3.0 + pulseValue * 2.0;

    canvas.drawOval(
      ovalRect,
      Paint()
        ..color = color.withAlpha((200 + (55 * pulseValue)).toInt())
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );
  }

  void _drawFaceBox(Canvas canvas, Size size) {
    final fb = faceBounds!;
    final pixelRect = Rect.fromLTRB(
      fb.left * size.width,
      fb.top * size.height,
      fb.right * size.width,
      fb.bottom * size.height,
    );

    canvas.drawRect(
      pixelRect,
      Paint()
        ..color = _ringColor().withAlpha(120)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  void _drawCheckmark(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.80);
    const radius = 18.0;

    // Green circle background.
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = Colors.green.shade600,
    );

    // White tick.
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(center.dx - radius * 0.45, center.dy)
      ..lineTo(center.dx - radius * 0.05, center.dy + radius * 0.4)
      ..lineTo(center.dx + radius * 0.5, center.dy - radius * 0.35);

    canvas.drawPath(path, paint);
  }

  Color _ringColor() {
    switch (livenessState) {
      case LivenessState.livenessVerified:
        return Colors.green.shade400;
      case LivenessState.failed:
        return Colors.red.shade400;
      case LivenessState.detecting:
      case LivenessState.idle:
        return Colors.amber.shade300;
    }
  }

  /// Returns a centred oval that fills ~65% of width and ~55% of height.
  Rect _ovalRect(Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.46;
    final rx = size.width * 0.33;
    final ry = size.height * 0.28;
    return Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2);
  }

  @override
  bool shouldRepaint(FaceOverlayPainter oldDelegate) =>
      oldDelegate.livenessState != livenessState ||
      oldDelegate.faceBounds != faceBounds ||
      oldDelegate.pulseValue != pulseValue;
}
