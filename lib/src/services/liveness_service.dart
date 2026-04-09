import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:camera/camera.dart';
import 'package:face_anti_spoofing_detector/face_anti_spoofing_detector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show Rect; // dart:ui Rect re-exported

/// Result of a single liveness check pass.
enum LivenessCheckOutcome {
  /// No face was supplied or model not ready.
  noFace,

  /// Face detected but liveness score is below threshold.
  livenessFailed,

  /// Face is live — score ≥ threshold.
  livenessVerified,
}

class LivenessCheckResult {
  final LivenessCheckOutcome outcome;

  /// Raw confidence score from the anti-spoofing model (0.0 spoof → 1.0 live).
  final double? score;

  const LivenessCheckResult({required this.outcome, this.score});
}

/// Wraps [FaceAntiSpoofingDetector] (MiniFASNet – Silent-Face-Anti-Spoofing)
/// and provides a simple per-frame liveness check.
class LivenessService {
  bool _initialized = false;

  /// Score threshold above which a face is considered live.
  final double threshold;

  LivenessService({this.threshold = 0.7});

  /// Loads the MiniFASNet TFLite model into memory.
  Future<void> initialize() async {
    if (_initialized) return;
    final status = await FaceAntiSpoofingDetector.initialize();
    if (status != true) {
      throw Exception(
          'LivenessService: FaceAntiSpoofingDetector.initialize() returned false');
    }
    _initialized = true;
  }

  /// Runs the anti-spoofing model on [image] using [faceRect] (normalised 0–1)
  /// to crop the face region.
  Future<LivenessCheckResult> check({
    required CameraImage image,
    required Rect faceRect,
    required int imageWidth,
    required int imageHeight,
    int orientation = 7,
  }) async {
    if (!_initialized) {
      return const LivenessCheckResult(outcome: LivenessCheckOutcome.noFace);
    }

    try {
      final yuvBytes = _extractYuvBytes(image);

      // Convert normalised face rect to pixel bounding box (dart:ui Rect with
      // double coordinates, as expected by face_anti_spoofing_detector).
      final pixelRect = Rect.fromLTRB(
        faceRect.left * imageWidth,
        faceRect.top * imageHeight,
        faceRect.right * imageWidth,
        faceRect.bottom * imageHeight,
      );

      final confidenceScore = await FaceAntiSpoofingDetector.detect(
        yuvBytes: yuvBytes,
        previewWidth: imageWidth,
        previewHeight: imageHeight,
        orientation: orientation,
        faceContour: pixelRect,
      );

      final score = confidenceScore ?? 0.0;
      final outcome = score >= threshold
          ? LivenessCheckOutcome.livenessVerified
          : LivenessCheckOutcome.livenessFailed;

      return LivenessCheckResult(outcome: outcome, score: score);
    } catch (e) {
      debugPrint('LivenessService.check error: $e');
      return const LivenessCheckResult(
          outcome: LivenessCheckOutcome.livenessFailed, score: 0.0);
    }
  }

  /// Concatenates all YUV plane bytes into a single [Uint8List].
  Uint8List _extractYuvBytes(CameraImage image) {
    int totalLength = 0;
    for (final plane in image.planes) {
      totalLength += plane.bytes.length;
    }
    final result = Uint8List(totalLength);
    int offset = 0;
    for (final plane in image.planes) {
      result.setRange(offset, offset + plane.bytes.length, plane.bytes);
      offset += plane.bytes.length;
    }
    return result;
  }

  /// Releases native resources held by the anti-spoofing model.
  Future<void> dispose() async {
    if (!_initialized) return;
    await FaceAntiSpoofingDetector.destroy();
    _initialized = false;
  }
}
