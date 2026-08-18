import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/features/face/domain/face_gate.dart';

void main() {
  group('FaceGate', () {
    const FaceGate gate = FaceGate();

    FaceMetrics goodMetrics() => const FaceMetrics(
      yaw: 0,
      pitch: 0,
      roll: 0,
      smileProbability: 0.9,
      leftEyeOpenProbability: 0.9,
      rightEyeOpenProbability: 0.9,
    );

    test('passes a centered, smiling, eyes-open face', () {
      final result = gate.evaluate(goodMetrics());
      expect(result.passed, isTrue);
      expect(result.reason, isNull);
    });

    test('rejects excessive yaw rotation', () {
      final result = gate.evaluate(
        goodMetrics()._copy(yaw: 20.0),
      );
      expect(result.passed, isFalse);
      expect(result.reason, 'Hadap lurus ke depan kamera.');
    });

    test('rejects excessive pitch rotation', () {
      final result = gate.evaluate(
        goodMetrics()._copy(pitch: -20.0),
      );
      expect(result.passed, isFalse);
      expect(result.reason, 'Hadap lurus ke depan kamera.');
    });

    test('accepts rotation exactly at the 15 degree boundary', () {
      final result = gate.evaluate(
        goodMetrics()._copy(yaw: 15.0, pitch: -15.0),
      );
      expect(result.passed, isTrue);
    });

    test('rejects closed left eye below 0.6 threshold', () {
      final result = gate.evaluate(
        goodMetrics()._copy(leftEyeOpenProbability: 0.5),
      );
      expect(result.passed, isFalse);
      expect(result.reason, 'Pastikan kedua mata terbuka saat verifikasi.');
    });

    test('rejects closed right eye below 0.6 threshold', () {
      final result = gate.evaluate(
        goodMetrics()._copy(rightEyeOpenProbability: 0.4),
      );
      expect(result.passed, isFalse);
      expect(result.reason, 'Pastikan kedua mata terbuka saat verifikasi.');
    });

    test('rejects unsmiling face below smile threshold', () {
      final result = gate.evaluate(
        goodMetrics()._copy(smileProbability: 0.2),
      );
      expect(result.passed, isFalse);
      expect(
        result.reason,
        'Mohon tersenyum saat mengambil foto untuk verifikasi liveness.',
      );
    });

    test('never passes when no metrics are provided (fail-closed default)', () {
      const FaceGate strictGate = FaceGate();
      final result = strictGate.evaluate(
        const FaceMetrics(
          yaw: 0,
          pitch: 0,
          roll: 0,
          smileProbability: 0,
          leftEyeOpenProbability: 0,
          rightEyeOpenProbability: 0,
        ),
      );
      expect(result.passed, isFalse);
    });

    test('respects custom config thresholds', () {
      const looseGate = FaceGate(
        config: FaceGateConfig(
          maxRotationDegrees: 30,
          minEyesOpenProbability: 0.2,
          minSmileProbability: 0.1,
        ),
      );
      final result = looseGate.evaluate(
        const FaceMetrics(
          yaw: 25,
          pitch: 5,
          roll: 0,
          smileProbability: 0.15,
          leftEyeOpenProbability: 0.5,
          rightEyeOpenProbability: 0.5,
        ),
      );
      expect(result.passed, isTrue);
    });
  });
}

extension on FaceMetrics {
  FaceMetrics _copy({
    double? yaw,
    double? pitch,
    double? roll,
    double? smileProbability,
    double? leftEyeOpenProbability,
    double? rightEyeOpenProbability,
  }) {
    return FaceMetrics(
      yaw: yaw ?? this.yaw,
      pitch: pitch ?? this.pitch,
      roll: roll ?? this.roll,
      smileProbability: smileProbability ?? this.smileProbability,
      leftEyeOpenProbability:
          leftEyeOpenProbability ?? this.leftEyeOpenProbability,
      rightEyeOpenProbability:
          rightEyeOpenProbability ?? this.rightEyeOpenProbability,
    );
  }
}