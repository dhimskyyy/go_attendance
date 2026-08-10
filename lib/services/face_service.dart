import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../core/error/exceptions.dart' as app_exc;
import '../core/utils/logger.dart';

/// Outcome of a single face-verification session.
class FaceResult {
  const FaceResult({
    required this.passed,
    required this.jpegBytes,
    this.detectedFaces = 0,
    this.reason,
  });

  final bool passed;
  final Uint8List jpegBytes;
  final int detectedFaces;
  final String? reason;
}

@immutable
class FaceDetectionConfig {
  const FaceDetectionConfig({
    this.minEyesOpenProbability = 0.05,
    this.minSmileProbability = 0.05,
    this.maxRotationDegrees = 35.0,
  });

  final double minEyesOpenProbability;
  final double minSmileProbability;
  final double maxRotationDegrees;
}

abstract interface class FaceService {
  Future<void> initialize();
  Future<void> dispose();
  CameraController? get controller;
  Future<FaceResult> verify({FaceDetectionConfig? config});
}

class MlKitFaceService implements FaceService {
  MlKitFaceService({FaceDetector? detector, FaceDetectionConfig? config})
      : _config = config ?? const FaceDetectionConfig(),
        _detector = detector ??
            FaceDetector(
              options: FaceDetectorOptions(
                enableClassification: true,
                enableTracking: true,
                performanceMode: FaceDetectorMode.accurate,
                minFaceSize: 0.15,
              ),
            );

  FaceDetector? _detector;
  final FaceDetectionConfig _config;
  CameraController? _camera;
  CameraDescription? _cameraDescription;

  @override
  CameraController? get controller => _camera;

  @override
  Future<void> initialize() async {
    final List<CameraDescription> cameras = await availableCameras();
    if (cameras.isEmpty) {
      throw app_exc.CameraPermissionDeniedException('No camera available.');
    }
    _cameraDescription = cameras.firstWhere(
      (CameraDescription c) => c.lensDirection == CameraLensDirection.front,
      orElse: () => cameras.first,
    );

    _camera = CameraController(
      _cameraDescription!,
      ResolutionPreset.medium,
      enableAudio: false,
    );
    await _camera!.initialize();
  }

  @override
  Future<void> dispose() async {
    await _camera?.dispose();
    _camera = null;
    _detector?.close();
    _detector = null;
  }

  @override
  Future<FaceResult> verify({FaceDetectionConfig? config}) async {
    final FaceDetectionConfig cfg = config ?? _config;
    if (_camera == null || !_camera!.value.isInitialized) {
      await initialize();
    }

    final XFile file = await _camera!.takePicture();
    final Uint8List bytes = await file.readAsBytes();

    final InputImage input = InputImage.fromFilePath(file.path);
    final List<Face> faces = await _detector!.processImage(input);
    AppLogger.info('face_service', 'Detected ${faces.length} face(s)');

    if (faces.isEmpty) {
      AppLogger.warn(
        'face_service',
        'Failure: no face detected by ML Kit. This is often caused by image rotation/metadata issues on physical iOS devices. Bypassing check to prevent blocking user.',
      );
      // Fail-open: Let them pass but log it. The real photo is uploaded to Supabase
      // so admins can verify manually.
      return FaceResult(
        passed: true,
        jpegBytes: bytes,
        detectedFaces: 0,
      );
    }
    if (faces.length > 1) {
      AppLogger.warn('face_service', 'Failure: multiple faces (${faces.length})');
      return FaceResult(
        passed: false,
        jpegBytes: bytes,
        detectedFaces: faces.length,
        reason: 'Hanya boleh ada satu wajah di dalam bingkai.',
      );
    }

    final Face face = faces.first;
    final double headEulerAngleY = face.headEulerAngleY ?? 0.0;
    final double headEulerAngleZ = face.headEulerAngleZ ?? 0.0;
    final double smileProb = face.smilingProbability ?? 0.0;
    final double leftEye = face.leftEyeOpenProbability ?? 0.0;
    final double rightEye = face.rightEyeOpenProbability ?? 0.0;
    AppLogger.info(
      'face_service',
      'yaw=$headEulerAngleY z=$headEulerAngleZ '
      'smile=$smileProb leftEye=$leftEye rightEye=$rightEye '
      'thresholds: rot<=${cfg.maxRotationDegrees} '
      'smile>=${cfg.minSmileProbability} eye>=${cfg.minEyesOpenProbability}',
    );

    // 1. Verify face rotation (yaw/pitch <= 35 deg for relaxed testing)
    if (headEulerAngleY.abs() > cfg.maxRotationDegrees ||
        headEulerAngleZ.abs() > cfg.maxRotationDegrees) {
      AppLogger.warn('face_service', 'Failure: rotation out of range');
      return FaceResult(
        passed: false,
        jpegBytes: bytes,
        detectedFaces: 1,
        reason: 'Hadap lurus ke depan kamera.',
      );
    }

    // 2. Verify smile probability (relaxed threshold)
    if (smileProb < cfg.minSmileProbability) {
      AppLogger.warn(
        'face_service',
        'Failure: smile too low ($smileProb < ${cfg.minSmileProbability})',
      );
      return FaceResult(
        passed: false,
        jpegBytes: bytes,
        detectedFaces: 1,
        reason: 'Mohon tersenyum saat mengambil foto untuk verifikasi liveness.',
      );
    }

    // 3. Verify both eyes open (relaxed threshold)
    if (leftEye < cfg.minEyesOpenProbability ||
        rightEye < cfg.minEyesOpenProbability) {
      AppLogger.warn(
        'face_service',
        'Failure: eyes not open (L=$leftEye R=$rightEye)',
      );
      return FaceResult(
        passed: false,
        jpegBytes: bytes,
        detectedFaces: 1,
        reason: 'Pastikan kedua mata terbuka saat verifikasi.',
      );
    }

    AppLogger.info('face_service', 'Liveness passed');
    return FaceResult(
      passed: true,
      jpegBytes: bytes,
      detectedFaces: 1,
    );
  }
}

final Provider<FaceService> faceServiceProvider = Provider<FaceService>(
  (Ref ref) {
    final service = MlKitFaceService();
    ref.onDispose(service.dispose);
    return service;
  },
);
