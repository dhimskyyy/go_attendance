import 'package:flutter/foundation.dart';

/// Normalized face metrics extracted from a single detected face.
///
/// Pure data holder so face-gating logic stays testable without ML Kit.
@immutable
class FaceMetrics {
  const FaceMetrics({
    required this.yaw,
    required this.pitch,
    required this.roll,
    required this.smileProbability,
    required this.leftEyeOpenProbability,
    required this.rightEyeOpenProbability,
  });

  final double yaw;
  final double pitch;
  final double roll;
  final double smileProbability;
  final double leftEyeOpenProbability;
  final double rightEyeOpenProbability;
}

/// Immutable result of one face-quality gate evaluation.
class FaceGateResult {
  const FaceGateResult({required this.passed, this.reason});

  final bool passed;
  final String? reason;
}

/// Configuration for the face-quality gate. Defaults follow TDD §10.2:
/// yaw/pitch tolerance ±15°, eye-open probability ≥ 0.6, and a smile/blink
/// liveness gesture.
@immutable
class FaceGateConfig {
  const FaceGateConfig({
    this.maxRotationDegrees = 15.0,
    this.minEyesOpenProbability = 0.6,
    this.minSmileProbability = 0.3,
  });

  final double maxRotationDegrees;
  final double minEyesOpenProbability;
  final double minSmileProbability;
}

/// Pure face-quality gate (TDD §10.2 / §10.8). Encapsulates all threshold
/// decisions so the ML Kit service only translates detector output into
/// [FaceMetrics]. Never returns `passed` for a metric that fails a gate —
/// fail-closed by construction (BR-17 / AC-CI-5).
class FaceGate {
  const FaceGate({FaceGateConfig? config})
    : _config = config ?? const FaceGateConfig();

  final FaceGateConfig _config;

  FaceGateResult evaluate(FaceMetrics m) {
    // 1. Head rotation tolerance ±15°.
    if (m.yaw.abs() > _config.maxRotationDegrees ||
        m.pitch.abs() > _config.maxRotationDegrees) {
      return const FaceGateResult(
        passed: false,
        reason: 'Hadap lurus ke depan kamera.',
      );
    }

    // 2. Both eyes open.
    if (m.leftEyeOpenProbability < _config.minEyesOpenProbability ||
        m.rightEyeOpenProbability < _config.minEyesOpenProbability) {
      return const FaceGateResult(
        passed: false,
        reason: 'Pastikan kedua mata terbuka saat verifikasi.',
      );
    }

    // 3. Liveness gesture (smile or blink). A smile above threshold is the
    //    practical single-shot liveness signal; blink detection requires a
    //    multi-frame stream (roadmap, TDD §10.7).
    if (m.smileProbability < _config.minSmileProbability) {
      return const FaceGateResult(
        passed: false,
        reason: 'Mohon tersenyum saat mengambil foto untuk verifikasi liveness.',
      );
    }

    return const FaceGateResult(passed: true);
  }
}