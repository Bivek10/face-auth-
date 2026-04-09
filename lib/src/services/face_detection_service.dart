import 'dart:math' as math;
import 'dart:ui' show Rect;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

/// Result of a single frame face detection pass.
class FaceDetectionResult {
  /// Bounding boxes of detected faces in normalised coordinates (0.0–1.0).
  final List<Rect> faces;

  /// Whether a usable primary face was found.
  bool get hasFace => faces.isNotEmpty;

  /// The largest detected face, or null if none found.
  Rect? get primaryFace => faces.isEmpty
      ? null
      : faces.reduce(
          (a, b) => a.width * a.height >= b.width * b.height ? a : b);

  const FaceDetectionResult({this.faces = const []});
}

/// Detects faces in camera frames using OpenCV Haar Cascade classification.
///
/// All rectangles are returned in **normalised coordinates** (values between
/// 0.0 and 1.0 relative to the frame width/height).
class FaceDetectionService {
  cv.CascadeClassifier? _cascade;
  bool _initialized = false;

  /// Minimum fraction of frame area a face must cover to be accepted.
  final double minFaceSizeRatio;

  FaceDetectionService({this.minFaceSizeRatio = 0.15});

  /// Loads the Haar Cascade XML from [xmlPath] (absolute filesystem path).
  Future<void> initialize(String xmlPath) async {
    if (_initialized) return;
    _cascade = cv.CascadeClassifier.fromFile(xmlPath);
    _initialized = true;
  }

  /// Detects faces in [image] coming from the camera image stream.
  Future<FaceDetectionResult> detect(CameraImage image) async {
    if (!_initialized || _cascade == null) return const FaceDetectionResult();

    try {
      final mat = _cameraImageToMat(image);
      if (mat == null) return const FaceDetectionResult();

      final gray = cv.cvtColor(mat, cv.COLOR_BGR2GRAY);
      final equalized = cv.equalizeHist(gray);
      gray.dispose();

      final frameW = image.width.toDouble();
      final frameH = image.height.toDouble();
      final minFacePixels =
          (math.sqrt(frameW * frameH * minFaceSizeRatio)).toInt();

      // detectMultiScale returns VecRect directly in opencv_dart 1.x
      final vecRects = _cascade!.detectMultiScale(
        equalized,
        scaleFactor: 1.1,
        minNeighbors: 4,
        minSize: (minFacePixels, minFacePixels),
      );

      mat.dispose();
      equalized.dispose();

      final normalised = <Rect>[];
      for (int i = 0; i < vecRects.length; i++) {
        final r = vecRects[i];
        normalised.add(Rect.fromLTWH(
          r.x / frameW,
          r.y / frameH,
          r.width / frameW,
          r.height / frameH,
        ));
      }
      vecRects.dispose();

      return FaceDetectionResult(faces: normalised);
    } catch (e) {
      debugPrint('FaceDetectionService.detect error: $e');
      return const FaceDetectionResult();
    }
  }

  cv.Mat? _cameraImageToMat(CameraImage image) {
    try {
      if (image.format.group == ImageFormatGroup.yuv420) {
        return _yuv420ToMat(image);
      } else if (image.format.group == ImageFormatGroup.bgra8888) {
        return _bgraToMat(image);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  cv.Mat _yuv420ToMat(CameraImage image) {
    final plane = image.planes[0];
    final bytes = plane.bytes;
    final mat =
        cv.Mat.fromList(image.height, image.width, cv.MatType.CV_8UC1, bytes);
    final bgr = cv.cvtColor(mat, cv.COLOR_GRAY2BGR);
    mat.dispose();
    return bgr;
  }

  cv.Mat _bgraToMat(CameraImage image) {
    final plane = image.planes[0];
    final bytes = plane.bytes;
    final mat =
        cv.Mat.fromList(image.height, image.width, cv.MatType.CV_8UC4, bytes);
    final bgr = cv.cvtColor(mat, cv.COLOR_BGRA2BGR);
    mat.dispose();
    return bgr;
  }

  void dispose() {
    _cascade?.dispose();
    _cascade = null;
    _initialized = false;
  }
}
