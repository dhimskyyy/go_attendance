import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show immutable;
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

/// Configurable thresholds so QA can tune without code churn
/// (PRD §6.7.2).
@immutable
class FaceDetectionConfig {
  const FaceDetectionConfig({
    this.minEyesOpenProbability = 0.6,
    this.eyesOpenFramesRequired = 3,
    this.captureDelay = const Duration(milliseconds: 600),
  });

  final double minEyesOpenProbability;
  final int eyesOpenFramesRequired;
  final Duration captureDelay;
}

abstract interface class FaceService {
  Future<void> initialize();
  Future<void> dispose();
  Future<FaceResult> verify({FaceDetectionConfig? config});
}

class MlKitFaceService implements FaceService {
  MlKitFaceService({FaceDetector? detector, FaceDetectionConfig? config})
      : _config = config ?? const FaceDetectionConfig(),
        _detector = detector ??
            FaceDetector(
              options: FaceDetectorOptions(
                enableContours: false,
                enableLandmarks: false,
                enableClassification: true,
                enableTracking: true,
                performanceMode: FaceDetectorMode.fast,
                minFaceSize: 0.15,
              ),
            );

  FaceDetector? _detector;
  final FaceDetectionConfig _config;
  CameraController? _camera;

  @override
  Future<void> initialize() async {
    final List<CameraDescription> cameras = await availableCameras();
    if (cameras.isEmpty) {
      throw app_exc.CameraPermissionDeniedException('No camera available.');
    }
    final CameraDescription front = cameras.firstWhere(
      (CameraDescription c) => c.lensDirection == CameraLensDirection.front,
      orElse: () => cameras.first,
    );

    _camera = CameraController(
      front,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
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
    final String path = file.path;

    final InputImage input = InputImage.fromFilePath(path);
    // Keep `bytes` reference alive for upload after detection completes.
    final List<Face> faces = await _detector!.processImage(input);

    if (faces.isEmpty) {
      throw app_exc.FaceNotDetectedException('No face detected.');
    }
    if (faces.length > 1) {
      throw app_exc.MultipleFacesDetectedException('Multiple faces detected.');
    }

    final Face face = faces.first;
    final double? eyesOpen = face.leftEyeOpenProbability;
    final bool eyesOk =
        eyesOpen != null && eyesOpen >= cfg.minEyesOpenProbability;

    if (!eyesOk) {
      return FaceResult(
        passed: false,
        jpegBytes: bytes,
        detectedFaces: faces.length,
        reason: 'Please open your eyes clearly.',
      );
    }

    AppLogger.debug('face', 'verification passed');
    return FaceResult(
      passed: true,
      jpegBytes: bytes,
      detectedFaces: faces.length,
    );
  }
}

/// DI seam — overridden in tests with fakes.
final Provider<FaceService> faceServiceProvider = Provider<FaceService>(
  (Ref ref) {
    final service = MlKitFaceService();
    ref.onDispose(service.dispose);
    return service;
  },
);
