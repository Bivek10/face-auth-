import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../controllers/face_capture_controller.dart';
import '../models/face_capture_config.dart';
import '../models/liveness_state.dart';
import 'capture_button.dart';
import 'face_overlay_painter.dart';

/// The primary public widget of `face_capture_guard`.
///
/// Shows a live camera preview with a face-alignment oval overlay and a
/// shutter button that is enabled only once a live face is passively verified
/// via the MiniFASNet (Silent-Face-Anti-Spoofing) model.
///
/// ```dart
/// FaceCaptureWidget(
///   config: FaceCaptureConfig(livenessThreshold: 0.75),
///   onCaptured: (result) {
///     print('Captured: ${result.image.path}');
///   },
/// )
/// ```
class FaceCaptureWidget extends StatefulWidget {
  /// Tuning parameters for camera and liveness detection.
  final FaceCaptureConfig config;

  /// Fired when the user taps the capture button and the photo is taken.
  final void Function(FaceCaptureResult result)? onCaptured;

  /// Fired once a face is detected in the frame (before liveness passes).
  final VoidCallback? onFaceDetected;

  /// Fired once liveness is verified and the capture button becomes enabled.
  final VoidCallback? onLivenessVerified;

  /// Fired on unrecoverable errors (permission denied, camera init failed, etc.).
  final void Function(FaceCaptureError error)? onError;

  /// Optional replacement for the default capture button widget.
  /// Receives a [BuildContext] and [FaceCaptureController].
  final Widget Function(BuildContext, FaceCaptureController)? captureButtonBuilder;

  /// Widget shown while the camera and model are initialising.
  final Widget? loadingWidget;

  /// Widget shown when camera permission has been permanently denied.
  final Widget? permissionDeniedWidget;

  const FaceCaptureWidget({
    super.key,
    this.config = const FaceCaptureConfig(),
    this.onCaptured,
    this.onFaceDetected,
    this.onLivenessVerified,
    this.onError,
    this.captureButtonBuilder,
    this.loadingWidget,
    this.permissionDeniedWidget,
  });

  @override
  State<FaceCaptureWidget> createState() => _FaceCaptureWidgetState();
}

class _FaceCaptureWidgetState extends State<FaceCaptureWidget>
    with SingleTickerProviderStateMixin {
  late final FaceCaptureController _controller;
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;

  bool _permissionDenied = false;
  bool _initialising = true;

  @override
  void initState() {
    super.initState();

    _controller = FaceCaptureController(config: widget.config);

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    _pulseAnimation = CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    );

    _controller.addListener(_onControllerChange);
    _initCamera();
  }

  void _onControllerChange() {
    if (!mounted) return;

    if (_controller.livenessState == LivenessState.livenessVerified) {
      _pulseController.stop();
      widget.onLivenessVerified?.call();
    } else if (_controller.livenessState == LivenessState.detecting) {
      if (!_pulseController.isAnimating) _pulseController.repeat(reverse: true);
    }

    if (_controller.faceBounds != null) {
      widget.onFaceDetected?.call();
    }

    setState(() {});
  }

  Future<void> _initCamera() async {
    final status = await Permission.camera.request();
    if (!mounted) return;

    if (status.isPermanentlyDenied || status.isDenied) {
      setState(() {
        _permissionDenied = true;
        _initialising = false;
      });
      widget.onError?.call(
        const FaceCaptureError(
          code: FaceCaptureErrorCode.permissionDenied,
          message: 'Camera permission was denied.',
        ),
      );
      return;
    }

    try {
      await _controller.initialize();
    } on FaceCaptureError catch (e) {
      widget.onError?.call(e);
    } catch (e) {
      widget.onError?.call(FaceCaptureError(
        code: FaceCaptureErrorCode.unknown,
        message: e.toString(),
        originalError: e,
      ));
    } finally {
      if (mounted) setState(() => _initialising = false);
    }
  }

  Future<void> _onCaptureTap() async {
    final result = await _controller.capture();
    if (result != null && mounted) {
      widget.onCaptured?.call(result);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChange);
    _controller.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_permissionDenied) {
      return widget.permissionDeniedWidget ?? _defaultPermissionDenied();
    }

    if (_initialising || !_controller.isCameraReady) {
      return widget.loadingWidget ?? _defaultLoading();
    }

    return ChangeNotifierProvider<FaceCaptureController>.value(
      value: _controller,
      child: _buildPreview(),
    );
  }

  Widget _buildPreview() {
    return ClipRRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // ── Camera preview ──────────────────────────────────────────────
          _MirroredCameraPreview(controller: _controller.cameraController!),

          // ── Overlay: oval guide + face rect + checkmark ─────────────────
          AnimatedBuilder(
            animation: _pulseAnimation,
            builder: (context, _) {
              return CustomPaint(
                painter: FaceOverlayPainter(
                  livenessState: _controller.livenessState,
                  faceBounds: _controller.faceBounds,
                  pulseValue: _pulseAnimation.value,
                ),
              );
            },
          ),

          // ── Capture button ───────────────────────────────────────────────
          Positioned(
            bottom: 40,
            left: 0,
            right: 0,
            child: Center(
              child: widget.captureButtonBuilder != null
                  ? widget.captureButtonBuilder!(context, _controller)
                  : CaptureButton(
                      livenessState: _controller.livenessState,
                      isCapturing: _controller.capturing,
                      onCapture: _onCaptureTap,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _defaultLoading() {
    return const ColoredBox(
      color: Colors.black,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 16),
            Text(
              'Starting camera…',
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _defaultPermissionDenied() {
    return const ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(32.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.no_photography, color: Colors.white54, size: 56),
              SizedBox(height: 16),
              Text(
                'Camera permission is required.\nPlease enable it in Settings.',
                style: TextStyle(color: Colors.white70, fontSize: 14),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mirrors the camera preview horizontally when using the front camera,
/// matching the natural "selfie mirror" expectation.
class _MirroredCameraPreview extends StatelessWidget {
  final CameraController controller;

  const _MirroredCameraPreview({required this.controller});

  @override
  Widget build(BuildContext context) {
    final isFront =
        controller.description.lensDirection == CameraLensDirection.front;
    final preview = CameraPreview(controller);
    if (!isFront) return preview;
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.diagonal3Values(-1.0, 1.0, 1.0),
      child: preview,
    );
  }
}
