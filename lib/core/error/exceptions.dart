/// Low-level exceptions raised by services / SDKs before the mapper turns
/// them into typed [Failure]s. DataSources may throw these; the repository
/// boundary catches them and converts to `Failure`.
class AppException implements Exception {
  AppException(this.message, [this.cause, this.stackTrace]);
  final String message;
  final Object? cause;
  final StackTrace? stackTrace;

  @override
  String toString() => 'AppException($message)';
}

class LocationServiceDisabledException extends AppException {
  LocationServiceDisabledException(super.message);
}

class LocationPermissionDeniedException extends AppException {
  LocationPermissionDeniedException(super.message);
}

class MockLocationDetectedException extends AppException {
  MockLocationDetectedException(super.message);
}

class CameraPermissionDeniedException extends AppException {
  CameraPermissionDeniedException(super.message);
}

class FaceNotDetectedException extends AppException {
  FaceNotDetectedException(super.message);
}

class MultipleFacesDetectedException extends AppException {
  MultipleFacesDetectedException(super.message);
}

class StorageUploadException extends AppException {
  StorageUploadException(super.message);
}
