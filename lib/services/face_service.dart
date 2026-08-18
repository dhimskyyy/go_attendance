import 'dart:async';
import 'dart:ui' as ui;
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../core/error/exceptions.dart' as app_exc;
import '../core/utils/logger.dart';
import '../features/face/domain/face_gate.dart';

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

/// Face-quality thresholds (defaults follow TDD §10.2).
@immutable
class FaceDetectionConfig {
  const FaceDetectionConfig({
    this.minEyesOpenProbability = 0.6,
    this.minSmileProbability = 0.3,
    this.maxRotationDegrees = 15.0,
  });

  final double minEyesOpenProbability;
  final double minSmileProbability;
  final double maxRotationDegrees;

  FaceGateConfig toGateConfig() => FaceGateConfig(
    minEyesOpenProbability: minEyesOpenProbability,
    minSmileProbability: minSmileProbability,
    maxRotationDegrees: maxRotationDegrees,
  );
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
      _detector =
          detector ??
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

  Future<ui.Image> _decodeExifNormalized(Uint8List bytes) async {
    final ui.Codec codec = await ui.instantiateImageCodec(bytes);
    final ui.FrameInfo frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  @override
  Future<FaceResult> verify({FaceDetectionConfig? config}) async {
    final FaceDetectionConfig cfg = config ?? _config;
    if (_camera == null || !_camera!.value.isInitialized) {
      await initialize();
    }

    final XFile file = await _camera!.takePicture();
    final Uint8List bytes = await file.readAsBytes();

    // iOS front-camera snaps from the camera plugin carry EXIF rotation that
    // ML Kit's fromFilePath misinterprets (flutter-ml/google_ml_kit_flutter#570),
    // yielding 0 detected faces. Decode through Flutter's engine (applies EXIF)
    // and pass normalized raw pixels via fromBitmap.
    final ui.Image decoded = await _decodeExifNormalized(bytes);
    final InputImage input;
    try {
      final ByteData? rgba = await decoded.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      input = InputImage.fromBitmap(
        bitmap: rgba!.buffer.asUint8List(),
        width: decoded.width,
        height: decoded.height,
      );
    } finally {
      decoded.dispose();
    }
    final List<Face> faces = await _detector!.processImage(input);
    AppLogger.info('face_service', 'Detected ${faces.length} face(s)');

    // Fail-closed (BR-17 / AC-CI-5 / TDD §10.8): an attendance event is never
    // accepted without a successful face-detection result. No face → reject.
    if (faces.isEmpty) {
      AppLogger.warn('face_service', 'Failure: no face detected');
      return FaceResult(
        passed: false,
        jpegBytes: bytes,
        detectedFaces: 0,
        reason: 'Posisikan wajah Anda di tengah bingkai.',
      );
    }
    if (faces.length > 1) {
      AppLogger.warn(
        'face_service',
        'Failure: multiple faces (${faces.length})',
      );
      return FaceResult(
        passed: false,
        jpegBytes: bytes,
        detectedFaces: faces.length,
        reason: 'Hanya boleh ada satu wajah di dalam bingkai.',
      );
    }

    final Face face = faces.first;
    final FaceGate gate = FaceGate(config: cfg.toGateConfig());
    final FaceGateResult gateResult = gate.evaluate(
      FaceMetrics(
        yaw: face.headEulerAngleY ?? 0.0,
        pitch: face.headEulerAngleX ?? 0.0,
        roll: face.headEulerAngleZ ?? 0.0,
        smileProbability: face.smilingProbability ?? 0.0,
        leftEyeOpenProbability: face.leftEyeOpenProbability ?? 0.0,
        rightEyeOpenProbability: face.rightEyeOpenProbability ?? 0.0,
      ),
    );
    AppLogger.info(
      'face_service',
      'yaw=${face.headEulerAngleY} pitch=${face.headEulerAngleX} '
          'smile=${face.smilingProbability} '
          'leftEye=${face.leftEyeOpenProbability} '
          'rightEye=${face.rightEyeOpenProbability} '
          'passed=${gateResult.passed}',
    );

    if (!gateResult.passed) {
      return FaceResult(
        passed: false,
        jpegBytes: bytes,
        detectedFaces: 1,
        reason: gateResult.reason ?? 'Gagal memverifikasi wajah.',
      );
    }

    AppLogger.info('face_service', 'Liveness passed');
    return FaceResult(passed: true, jpegBytes: bytes, detectedFaces: 1);
  }
}

final Provider<FaceService> faceServiceProvider = Provider<FaceService>((
  Ref ref,
) {
  final service = MlKitFaceService();
  ref.onDispose(service.dispose);
  return service;
});
