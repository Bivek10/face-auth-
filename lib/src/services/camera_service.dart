import 'dart:async';
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';

/// Manages the [CameraController] lifecycle and provides raw YUV frame data
/// for downstream processing by the face detection and liveness services.
class CameraService {
  CameraController? _controller;
  StreamController<CameraImage>? _frameStreamController;

  /// The underlying camera controller. Null until [initialize] has completed.
  CameraController? get controller => _controller;

  /// Returns true when the camera is ready and the preview can be shown.
  bool get isInitialized => _controller?.value.isInitialized ?? false;

  /// Stream of raw [CameraImage] frames emitted by the camera's image stream.
  Stream<CameraImage> get frameStream {
    _frameStreamController ??= StreamController<CameraImage>.broadcast();
    return _frameStreamController!.stream;
  }

  /// Finds and initialises a camera matching [lensDirection] with [resolution].
  ///
  /// Throws a [CameraException] if no matching camera is found or initialisation fails.
  Future<void> initialize({
    required CameraLensDirection lensDirection,
    required ResolutionPreset resolution,
  }) async {
    final cameras = await availableCameras();
    final selected = cameras.firstWhere(
      (c) => c.lensDirection == lensDirection,
      orElse: () => cameras.first,
    );

    _controller = CameraController(
      selected,
      resolution,
      enableAudio: false,
      imageFormatGroup: defaultTargetPlatform == TargetPlatform.android
          ? ImageFormatGroup.yuv420
          : ImageFormatGroup.bgra8888,
    );

    await _controller!.initialize();
    await _startImageStream();
  }

  Future<void> _startImageStream() async {
    if (_controller == null || !_controller!.value.isInitialized) return;
    if (_controller!.value.isStreamingImages) return;

    _frameStreamController ??= StreamController<CameraImage>.broadcast();

    await _controller!.startImageStream((CameraImage image) {
      if (!(_frameStreamController?.isClosed ?? true)) {
        _frameStreamController!.add(image);
      }
    });
  }

  /// Captures a full-resolution still photo. The image stream is briefly paused
  /// during capture and restarted afterwards.
  Future<XFile> takePicture() async {
    if (_controller == null || !_controller!.value.isInitialized) {
      throw CameraException('notInitialized', 'Camera is not initialised.');
    }
    if (_controller!.value.isStreamingImages) {
      await _controller!.stopImageStream();
    }
    final file = await _controller!.takePicture();
    await _startImageStream();
    return file;
  }

  /// Releases all camera resources.
  Future<void> dispose() async {
    await _frameStreamController?.close();
    _frameStreamController = null;
    if (_controller != null) {
      if (_controller!.value.isStreamingImages) {
        await _controller!.stopImageStream();
      }
      await _controller!.dispose();
      _controller = null;
    }
  }
}
