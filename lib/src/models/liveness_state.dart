import 'dart:ui' show Rect;
import 'package:camera/camera.dart';

/// Represents the current phase of liveness detection.
enum LivenessState {
  /// Camera not yet initialised or widget just reset.
  idle,

  /// Camera is running and attempting to detect a valid face.
  detecting,

  /// A live face has been confirmed. Capture button is enabled.
  livenessVerified,

  /// Liveness check could not be passed (spoof detected, face lost, etc.).
  failed,
}

/// The captured photo and associated metadata returned via [FaceCaptureWidget.onCaptured].
class FaceCaptureResult {
  /// The captured image file.
  final XFile image;

  /// UTC timestamp of the capture.
  final DateTime capturedAt;

  /// Bounding box of the detected face within the camera frame at capture time.
  /// May be null if the face was not re-detected in the capture frame.
  final Rect? faceBounds;

  const FaceCaptureResult({
    required this.image,
    required this.capturedAt,
    this.faceBounds,
  });

  @override
  String toString() =>
      'FaceCaptureResult(image: ${image.path}, capturedAt: $capturedAt, faceBounds: $faceBounds)';
}

/// Error codes surfaced via [FaceCaptureWidget.onError].
enum FaceCaptureErrorCode {
  /// Camera permission was denied by the user or OS.
  permissionDenied,

  /// Camera could not be initialised (e.g. no camera available).
  cameraInitFailed,

  /// The anti-spoofing model failed to load or run.
  modelInitFailed,

  /// An unknown / unrecoverable error occurred.
  unknown,
}

/// Describes an error emitted by [FaceCaptureWidget].
class FaceCaptureError {
  final FaceCaptureErrorCode code;
  final String message;
  final Object? originalError;

  const FaceCaptureError({
    required this.code,
    required this.message,
    this.originalError,
  });

  @override
  String toString() => 'FaceCaptureError(code: $code, message: $message)';
}
