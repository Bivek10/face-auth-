/// face_capture_guard
///
/// A Flutter package that enables a camera capture button only when a real,
/// live human face is detected — no gestures required.
///
/// Uses OpenCV (opencv_dart) for face detection and the MiniVision
/// Silent-Face-Anti-Spoofing (MiniFASNet) model via
/// face_anti_spoofing_detector for passive liveness verification.
///
/// ## Quick Start
///
/// ```dart
/// import 'package:face_capture_guard/face_capture_guard.dart';
///
/// FaceCaptureWidget(
///   config: FaceCaptureConfig(livenessThreshold: 0.75),
///   onCaptured: (FaceCaptureResult result) {
///     final path = result.image.path;
///     // Use the captured image.
///   },
///   onError: (FaceCaptureError error) {
///     debugPrint('Error: ${error.code} — ${error.message}');
///   },
/// )
/// ```
library face_capture_guard;

export 'src/models/face_capture_config.dart';
export 'src/models/liveness_state.dart';
export 'src/controllers/face_capture_controller.dart'
    show FaceCaptureController;
export 'src/widgets/face_capture_widget.dart';
