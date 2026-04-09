import 'dart:async';
import 'dart:io';
import 'dart:ui' show Rect;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../models/face_capture_config.dart';
import '../models/liveness_state.dart';
import '../services/camera_service.dart';
import '../services/face_detection_service.dart';
import '../services/liveness_service.dart';

/// Central state-management class for [FaceCaptureWidget].
///
/// Orchestrates the camera → face detection → liveness pipeline and exposes
/// [livenessState], [faceBounds], and a [capture] method to consumers.
class FaceCaptureController extends ChangeNotifier {
  final FaceCaptureConfig config;
  final CameraService _cameraService;
  final FaceDetectionService _faceDetectionService;
  final LivenessService _livenessService;

  LivenessState _livenessState = LivenessState.idle;
  Rect? _faceBounds;
  String? _errorMessage;
  bool _capturing = false;

  /// Tracks how many consecutive frames have passed liveness.
  int _stableFrameCount = 0;

  StreamSubscription<CameraImage>? _frameSub;

  LivenessState get livenessState => _livenessState;
  Rect? get faceBounds => _faceBounds;
  String? get errorMessage => _errorMessage;
  bool get capturing => _capturing;
  CameraController? get cameraController => _cameraService.controller;
  bool get isCameraReady => _cameraService.isInitialized;

  FaceCaptureController({
    required this.config,
    CameraService? cameraService,
    FaceDetectionService? faceDetectionService,
    LivenessService? livenessService,
  })  : _cameraService = cameraService ?? CameraService(),
        _faceDetectionService = faceDetectionService ??
            FaceDetectionService(minFaceSizeRatio: config.minFaceSizeRatio),
        _livenessService = livenessService ??
            LivenessService(threshold: config.livenessThreshold);

  /// Initialises the camera and ML models, then starts frame processing.
  ///
  /// Throws [FaceCaptureError] if camera or model init fails.
  Future<void> initialize() async {
    _setState(LivenessState.idle);
    try {
      // Initialise anti-spoofing model.
      await _livenessService.initialize();
    } catch (e) {
      _setError('Failed to load liveness model: $e');
      throw FaceCaptureError(
        code: FaceCaptureErrorCode.modelInitFailed,
        message: 'Failed to initialise liveness model.',
        originalError: e,
      );
    }

    try {
      // Extract Haar cascade XML to a temp file OpenCV can read.
      final cascadePath = await _extractCascadeAsset();
      await _faceDetectionService.initialize(cascadePath);
    } catch (e) {
      debugPrint('FaceCaptureController: cascade init warning: $e');
      // Non-fatal — face detection degrades gracefully.
    }

    try {
      await _cameraService.initialize(
        lensDirection: config.cameraDirection,
        resolution: config.resolution,
      );
    } catch (e) {
      _setError('Camera initialisation failed: $e');
      throw FaceCaptureError(
        code: FaceCaptureErrorCode.cameraInitFailed,
        message: 'Camera could not be initialised.',
        originalError: e,
      );
    }

    _setState(LivenessState.detecting);
    _startFrameProcessing();
  }

  void _startFrameProcessing() {
    _frameSub?.cancel();
    _frameSub = _cameraService.frameStream.listen(_onFrame);
  }

  // Throttle: only process every Nth frame to avoid overloading the model.
  int _frameSkip = 0;
  static const int _kFrameInterval = 3;

  Future<void> _onFrame(CameraImage image) async {
    if (_livenessState == LivenessState.livenessVerified) return;
    if (_livenessState != LivenessState.detecting) return;

    _frameSkip++;
    if (_frameSkip % _kFrameInterval != 0) return;

    final imageW = image.width;
    final imageH = image.height;

    // Step 1: OpenCV face detection.
    final detectionResult = await _faceDetectionService.detect(image);
    if (!detectionResult.hasFace) {
      _stableFrameCount = 0;
      _setFaceBounds(null);
      return;
    }

    final primaryFace = detectionResult.primaryFace!;
    _setFaceBounds(primaryFace);

    // Step 2: Liveness check via MiniFASNet.
    final livenessResult = await _livenessService.check(
      image: image,
      faceRect: primaryFace,
      imageWidth: imageW,
      imageHeight: imageH,
    );

    if (livenessResult.outcome == LivenessCheckOutcome.livenessVerified) {
      _stableFrameCount++;
      if (_stableFrameCount >= config.stableFrameCount) {
        await Future.delayed(config.captureEnableDelay);
        _setState(LivenessState.livenessVerified);
      }
    } else {
      _stableFrameCount = 0;
    }
  }

  /// Captures a photo. Only succeeds when [livenessState] is [LivenessState.livenessVerified].
  ///
  /// Returns a [FaceCaptureResult] or null if not ready.
  Future<FaceCaptureResult?> capture() async {
    if (_livenessState != LivenessState.livenessVerified) return null;
    if (_capturing) return null;

    _capturing = true;
    notifyListeners();

    try {
      final file = await _cameraService.takePicture();
      return FaceCaptureResult(
        image: file,
        capturedAt: DateTime.now().toUtc(),
        faceBounds: _faceBounds,
      );
    } catch (e) {
      debugPrint('FaceCaptureController.capture error: $e');
      return null;
    } finally {
      _capturing = false;
      notifyListeners();
    }
  }

  /// Resets detection state back to [LivenessState.detecting] so the user
  /// can retake. Camera stream continues uninterrupted.
  void reset() {
    _stableFrameCount = 0;
    _setFaceBounds(null);
    _setState(LivenessState.detecting);
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  void _setState(LivenessState state) {
    if (_livenessState == state) return;
    _livenessState = state;
    notifyListeners();
  }

  void _setFaceBounds(Rect? bounds) {
    _faceBounds = bounds;
    notifyListeners();
  }

  void _setError(String msg) {
    _errorMessage = msg;
    _setState(LivenessState.failed);
  }

  /// Copies the bundled Haar cascade XML from package assets to a temp file
  /// so that the OpenCV C++ library can read it via a filesystem path.
  Future<String> _extractCascadeAsset() async {
    const assetKey =
        'packages/face_capture_guard/assets/haarcascade_frontalface_default.xml';
    final data = await rootBundle.load(assetKey);
    final bytes = data.buffer.asUint8List();
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/haarcascade_frontalface_default.xml');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  @override
  Future<void> dispose() async {
    await _frameSub?.cancel();
    await _cameraService.dispose();
    _faceDetectionService.dispose();
    await _livenessService.dispose();
    super.dispose();
  }
}
