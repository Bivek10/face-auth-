import 'package:flutter/material.dart';

import '../models/liveness_state.dart';

/// A shutter-style capture button whose appearance and interactivity reflect
/// the current [LivenessState].
///
/// Disabled (locked) when [livenessState] is not [LivenessState.livenessVerified].
/// Provides a smooth scale + colour transition when it becomes enabled.
class CaptureButton extends StatefulWidget {
  final LivenessState livenessState;
  final bool isCapturing;
  final VoidCallback? onCapture;

  /// Optional label to show below the button, e.g. "Look straight ahead".
  final String? statusLabel;

  const CaptureButton({
    super.key,
    required this.livenessState,
    required this.isCapturing,
    this.onCapture,
    this.statusLabel,
  });

  @override
  State<CaptureButton> createState() => _CaptureButtonState();
}

class _CaptureButtonState extends State<CaptureButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _opacityAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _scaleAnim = CurvedAnimation(parent: _controller, curve: Curves.elasticOut)
        .drive(Tween(begin: 0.85, end: 1.0));
    _opacityAnim = CurvedAnimation(parent: _controller, curve: Curves.easeIn)
        .drive(Tween(begin: 0.5, end: 1.0));

    _updateAnimation();
  }

  @override
  void didUpdateWidget(CaptureButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.livenessState != widget.livenessState) {
      _updateAnimation();
    }
  }

  void _updateAnimation() {
    if (widget.livenessState == LivenessState.livenessVerified) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  bool get _enabled =>
      widget.livenessState == LivenessState.livenessVerified &&
      !widget.isCapturing;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            return Transform.scale(
              scale: _scaleAnim.value,
              child: Opacity(
                opacity: _opacityAnim.value,
                child: child,
              ),
            );
          },
          child: GestureDetector(
            onTap: _enabled ? widget.onCapture : null,
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _enabled ? Colors.white : Colors.white38,
                border: Border.all(
                  color: _enabled ? Colors.white : Colors.white24,
                  width: 3,
                ),
                boxShadow: _enabled
                    ? [
                        BoxShadow(
                          color: Colors.white.withAlpha(80),
                          blurRadius: 12,
                          spreadRadius: 2,
                        )
                      ]
                    : [],
              ),
              child: Center(
                child: widget.isCapturing
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation(Colors.black),
                        ),
                      )
                    : Icon(
                        _enabled ? Icons.camera_alt : Icons.lock_outline,
                        color:
                            _enabled ? Colors.black87 : Colors.white60,
                        size: 28,
                      ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: Text(
            _statusText(),
            key: ValueKey(_statusText()),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w400,
              shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }

  String _statusText() {
    if (widget.statusLabel != null) return widget.statusLabel!;
    switch (widget.livenessState) {
      case LivenessState.idle:
        return 'Starting camera…';
      case LivenessState.detecting:
        return 'Look straight at the camera';
      case LivenessState.livenessVerified:
        return widget.isCapturing ? 'Capturing…' : 'Tap to capture';
      case LivenessState.failed:
        return 'Could not verify — please try again';
    }
  }
}
