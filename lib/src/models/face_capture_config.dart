import 'package:camera/camera.dart';

/// Configuration for [FaceCaptureWidget].
class FaceCaptureConfig {
  /// Which camera to use. Defaults to [CameraLensDirection.front].
  final CameraLensDirection cameraDirection;

  /// Camera resolution preset. Defaults to [ResolutionPreset.medium].
  final ResolutionPreset resolution;

  /// Minimum ratio of (face area / frame area) for a face to be considered
  /// valid. Prevents tiny, distant faces from triggering liveness.
  /// Range: 0.0–1.0. Default: 0.15.
  final double minFaceSizeRatio;

  /// Score threshold from the anti-spoofing model. Scores above this value
  /// are considered "live". Range: 0.0–1.0. Default: 0.7.
  final double livenessThreshold;

  /// Number of consecutive frames that must pass the liveness threshold before
  /// the capture button is enabled. Prevents single-frame false positives.
  /// Default: 10.
  final int stableFrameCount;

  /// Brief delay after liveness is verified before the button is enabled,
  /// giving the user a moment to see the visual feedback. Default: 400 ms.
  final Duration captureEnableDelay;

  const FaceCaptureConfig({
    this.cameraDirection = CameraLensDirection.front,
    this.resolution = ResolutionPreset.medium,
    this.minFaceSizeRatio = 0.15,
    this.livenessThreshold = 0.7,
    this.stableFrameCount = 10,
    this.captureEnableDelay = const Duration(milliseconds: 400),
  })  : assert(minFaceSizeRatio >= 0.0 && minFaceSizeRatio <= 1.0,
            'minFaceSizeRatio must be between 0.0 and 1.0'),
        assert(livenessThreshold >= 0.0 && livenessThreshold <= 1.0,
            'livenessThreshold must be between 0.0 and 1.0'),
        assert(stableFrameCount > 0, 'stableFrameCount must be > 0');

  FaceCaptureConfig copyWith({
    CameraLensDirection? cameraDirection,
    ResolutionPreset? resolution,
    double? minFaceSizeRatio,
    double? livenessThreshold,
    int? stableFrameCount,
    Duration? captureEnableDelay,
  }) {
    return FaceCaptureConfig(
      cameraDirection: cameraDirection ?? this.cameraDirection,
      resolution: resolution ?? this.resolution,
      minFaceSizeRatio: minFaceSizeRatio ?? this.minFaceSizeRatio,
      livenessThreshold: livenessThreshold ?? this.livenessThreshold,
      stableFrameCount: stableFrameCount ?? this.stableFrameCount,
      captureEnableDelay: captureEnableDelay ?? this.captureEnableDelay,
    );
  }

  @override
  String toString() => 'FaceCaptureConfig('
      'cameraDirection: $cameraDirection, '
      'resolution: $resolution, '
      'minFaceSizeRatio: $minFaceSizeRatio, '
      'livenessThreshold: $livenessThreshold, '
      'stableFrameCount: $stableFrameCount, '
      'captureEnableDelay: $captureEnableDelay)';
}
