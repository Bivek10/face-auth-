# face_capture_guard

[![pub package](https://img.shields.io/pub/v/face_capture_guard.svg)](https://pub.dev/packages/face_capture_guard)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://opensource.org/licenses/MIT)

A Flutter package that enables a camera capture button **only when a real, live human face is detected** — no gestures required.

Uses **OpenCV** (`opencv_dart`) for face detection and the **MiniVision Silent-Face-Anti-Spoofing (MiniFASNet)** TFLite model for passive liveness verification. Everything runs **on-device** — no cloud, no API keys.

---

## Features

- 📷 Live camera preview (front or back camera)
- 🧠 OpenCV Haar Cascade face detection
- 🛡 Passive liveness via MiniFASNet (Silent-Face-Anti-Spoofing)
- 🔒 Capture button disabled until liveness is verified
- 🎨 Animated oval guide overlay with state-aware colour coding
- 🔋 On-device inference — privacy-preserving, works offline
- 📱 Android (SDK ≥ 21) and iOS (≥ 12)

---

## Quick Start

```dart
import 'package:face_capture_guard/face_capture_guard.dart';

FaceCaptureWidget(
  config: FaceCaptureConfig(
    livenessThreshold: 0.75,   // 0.0 – 1.0
    stableFrameCount: 10,       // consecutive passing frames before enabling
  ),
  onCaptured: (FaceCaptureResult result) {
    print('Photo saved to: ${result.image.path}');
  },
  onLivenessVerified: () {
    print('Live face confirmed — button enabled');
  },
  onError: (FaceCaptureError error) {
    print('Error [${error.code}]: ${error.message}');
  },
)
```

---

## Platform Setup

### Android

In your app's `android/app/src/main/AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.CAMERA" />
```

Ensure `minSdkVersion` is at least `21` in `android/app/build.gradle`.

### iOS

In your app's `ios/Runner/Info.plist`:

```xml
<key>NSCameraUsageDescription</key>
<string>Camera access is needed for face liveness verification.</string>
```

Minimum iOS deployment target: **12.0**.

---

## API Reference

### `FaceCaptureWidget`

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `config` | `FaceCaptureConfig` | `FaceCaptureConfig()` | Tuning options |
| `onCaptured` | `void Function(FaceCaptureResult)?` | — | Fired after a photo is taken |
| `onFaceDetected` | `VoidCallback?` | — | Fired when any face appears in frame |
| `onLivenessVerified` | `VoidCallback?` | — | Fired when liveness passes |
| `onError` | `void Function(FaceCaptureError)?` | — | Fired on fatal errors |
| `captureButtonBuilder` | `Widget Function(BuildContext, FaceCaptureController)?` | — | Custom button widget |
| `loadingWidget` | `Widget?` | spinner | Shown during init |
| `permissionDeniedWidget` | `Widget?` | default message | Shown if camera permission denied |

### `FaceCaptureConfig`

| Property | Type | Default | Description |
|----------|------|---------|-------------|
| `cameraDirection` | `CameraLensDirection` | `front` | Camera to use |
| `resolution` | `ResolutionPreset` | `medium` | Camera resolution |
| `minFaceSizeRatio` | `double` | `0.15` | Min face/frame area ratio |
| `livenessThreshold` | `double` | `0.70` | MiniFASNet score threshold |
| `stableFrameCount` | `int` | `10` | Consecutive passing frames required |
| `captureEnableDelay` | `Duration` | `400ms` | Delay after liveness pass |

### `FaceCaptureResult`

```dart
class FaceCaptureResult {
  final XFile image;           // captured photo
  final DateTime capturedAt;   // UTC timestamp
  final Rect? faceBounds;      // normalised face bounding box at capture time
}
```

---

## How Liveness Works

```
Camera frame (YUV)
  → OpenCV Haar Cascade → face bounding box
  → MiniFASNet TFLite   → confidence score (0=spoof, 1=live)
  → score ≥ threshold for N stable frames → ✅ enable capture
```

**MiniFASNet** (Silent-Face-Anti-Spoofing by MiniVision AI) is a lightweight MobileNet-based CNN trained on real face vs. spoof attack datasets (printed photos, screens, 3D masks). It detects texture and depth anomalies that distinguish live faces from presentations.

> **Note**: This provides strong passive resistance to basic photo/screen attacks. For certified Level-2 liveness (government ID, financial KYC), consider a commercial SDK such as iProov or FaceTec.

---

## Security & Privacy

- All processing is **on-device** — no images or biometric data leave the device
- Images are not stored unless your app code explicitly saves the `XFile`
- Camera permission is requested at runtime via `permission_handler`

---

## Requirements

- Flutter ≥ 3.0 / Dart ≥ 3.5
- Android SDK ≥ 21
- iOS ≥ 12
