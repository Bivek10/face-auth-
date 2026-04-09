import 'package:flutter_test/flutter_test.dart';
import 'package:camera/camera.dart';
import 'package:face_capture_guard/face_capture_guard.dart';

void main() {
  group('FaceCaptureConfig', () {
    test('defaults are applied correctly', () {
      const config = FaceCaptureConfig();
      expect(config.cameraDirection, CameraLensDirection.front);
      expect(config.resolution, ResolutionPreset.medium);
      expect(config.minFaceSizeRatio, 0.15);
      expect(config.livenessThreshold, 0.7);
      expect(config.stableFrameCount, 10);
      expect(config.captureEnableDelay, const Duration(milliseconds: 400));
    });

    test('custom values are applied', () {
      const config = FaceCaptureConfig(
        cameraDirection: CameraLensDirection.back,
        resolution: ResolutionPreset.high,
        minFaceSizeRatio: 0.25,
        livenessThreshold: 0.85,
        stableFrameCount: 20,
        captureEnableDelay: Duration(milliseconds: 600),
      );
      expect(config.cameraDirection, CameraLensDirection.back);
      expect(config.livenessThreshold, 0.85);
      expect(config.stableFrameCount, 20);
    });

    test('copyWith overrides specific fields', () {
      const base = FaceCaptureConfig();
      final modified = base.copyWith(livenessThreshold: 0.9, stableFrameCount: 5);
      expect(modified.livenessThreshold, 0.9);
      expect(modified.stableFrameCount, 5);
      // Unchanged fields retain defaults.
      expect(modified.cameraDirection, CameraLensDirection.front);
      expect(modified.minFaceSizeRatio, 0.15);
    });

    test('assert throws on out-of-range minFaceSizeRatio', () {
      expect(
        () => FaceCaptureConfig(minFaceSizeRatio: 1.5),
        throwsA(isA<AssertionError>()),
      );
    });

    test('assert throws on out-of-range livenessThreshold', () {
      expect(
        () => FaceCaptureConfig(livenessThreshold: -0.1),
        throwsA(isA<AssertionError>()),
      );
    });

    test('assert throws on zero stableFrameCount', () {
      expect(
        () => FaceCaptureConfig(stableFrameCount: 0),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('LivenessState', () {
    test('enum contains all expected values', () {
      expect(LivenessState.values, containsAll([
        LivenessState.idle,
        LivenessState.detecting,
        LivenessState.livenessVerified,
        LivenessState.failed,
      ]));
    });
  });

  group('FaceCaptureError', () {
    test('toString includes code and message', () {
      const error = FaceCaptureError(
        code: FaceCaptureErrorCode.permissionDenied,
        message: 'Camera denied',
      );
      expect(error.toString(), contains('permissionDenied'));
      expect(error.toString(), contains('Camera denied'));
    });
  });

  group('FaceCaptureResult', () {
    test('captures required fields', () {
      final now = DateTime.now();
      final file = XFile('/tmp/test.jpg');
      final result = FaceCaptureResult(
        image: file,
        capturedAt: now,
        faceBounds: null,
      );
      expect(result.image.path, '/tmp/test.jpg');
      expect(result.capturedAt, now);
      expect(result.faceBounds, isNull);
    });
  });
}
