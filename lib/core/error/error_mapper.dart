import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'exceptions.dart';
import 'failures.dart';

/// Converts low-level exceptions into the sealed [Failure] hierarchy.
///
/// Repository implementations MUST funnel every caught exception through
/// [ErrorMapper.toFailure] before returning a [Left]. UI never sees raw
/// SDK errors.
class ErrorMapper {
  const ErrorMapper._();

  /// Allow tests to seed a custom mapper if needed; currently a no-op stub for
  /// future expansion.
  @visibleForTesting
  static Future<void> clear() async {}

  static Failure toFailure(Object error, [StackTrace? stack]) {
    if (error is Failure) return error;

    if (error is PostgrestException) {
      return _mapPostgrest(error);
    }
    if (error is AuthException) {
      return _mapAuth(error);
    }
    if (error is StorageException) {
      return _mapStorage(error);
    }
    if (error is FunctionsHttpException) {
      return _mapFunctions(error);
    }
    if (error is AppException) {
      return _mapApp(error);
    }
    if (error.toString().contains('SocketException') ||
        error.toString().contains('NetworkImage')) {
      return const NetworkFailure('You are offline. Check your connection.');
    }
    return UnknownFailure(error.toString());
  }

  static Failure _mapPostgrest(PostgrestException e) {
    final String code = e.code ?? '';
    final String msg = e.message;

    switch (code) {
      case '23505':
        return const ValidationFailure(
          'You have already checked in today.',
          ValidationReason.duplicate,
        );
      case 'P0001':
        return _mapRaiseException(msg);
      case '42501':
        return const AuthFailure('You are not allowed to perform this action.');
      default:
        return ServerFailure(msg);
    }
  }

  static Failure _mapRaiseException(String msg) {
    // Check the most specific tokens first — 'CHECKOUT_TOO_EARLY' contains
    // the substring 'TOO_EARLY', so order matters.
    if (msg.contains('OUT_OF_RANGE')) {
      return const ValidationFailure(
        'Anda berada di luar jangkauan, mohon coba lagi',
        ValidationReason.outOfRange,
      );
    }
    if (msg.contains('CHECKOUT_TOO_EARLY')) {
      return const ValidationFailure(
        'Presensi pulang baru dapat dilakukan mulai pukul 16:00.',
        ValidationReason.tooLate,
      );
    }
    if (msg.contains('NO_CHECKIN')) {
      return const ValidationFailure(
        'Anda belum melakukan presensi masuk hari ini.',
        ValidationReason.noCheckIn,
      );
    }
    if (msg.contains('TOO_EARLY')) {
      return const ValidationFailure(
        'Check-in opens at 06:00.',
        ValidationReason.tooEarly,
      );
    }
    if (msg.contains('DUPLICATE')) {
      return const ValidationFailure(
        'You have already checked in today.',
        ValidationReason.duplicate,
      );
    }
    if (msg.contains('HOLIDAY')) {
      return const ValidationFailure(
        'Today is a holiday. Check-in is disabled.',
        ValidationReason.holiday,
      );
    }
    if (msg.contains('ALREADY_CHECKED_OUT')) {
      return const ValidationFailure(
        'Anda sudah melakukan presensi pulang hari ini.',
        ValidationReason.duplicate,
      );
    }
    if (msg.contains('TOO_LATE')) {
      return const ValidationFailure(
        'Anda telah melewati batas waktu presensi masuk (07:15). '
        'Status Anda hari ini adalah terlambat.',
        ValidationReason.tooLate,
      );
    }
    return ServerFailure(msg);
  }

  static Failure _mapAuth(AuthException e) {
    final String msg = e.message.toLowerCase();
    if (msg.contains('invalid') ||
        msg.contains('credentials') ||
        msg.contains('invalid login')) {
      return const ValidationFailure(
        'Invalid email or password.',
        ValidationReason.invalidCredentials,
      );
    }
    if (msg.contains('already') ||
        msg.contains('registered') ||
        msg.contains('user already')) {
      return const ValidationFailure(
        'This email is already registered.',
        ValidationReason.emailInUse,
      );
    }
    if (msg.contains('password')) {
      return const ValidationFailure(
        'Password does not meet the policy.',
        ValidationReason.weakPassword,
      );
    }
    return AuthFailure(e.message);
  }

  static Failure _mapStorage(StorageException e) {
    return StorageFailure(e.message);
  }

  static Failure _mapFunctions(FunctionsHttpException e) {
    final dynamic details = e.details;
    if (details is Map && details['error'] is String) {
      final String msg = details['error'] as String;
      if (msg.toLowerCase().contains('forbidden') ||
          msg.toLowerCase().contains('admin role') ||
          msg.toLowerCase().contains('cross-school')) {
        return const AuthFailure('You are not allowed to perform this action.');
      }
      if (e.status == 404) {
        return const ServerFailure('Resource not found.');
      }
      return ServerFailure(msg);
    }
    if (e.status == 401) {
      return const AuthFailure('Session expired. Please sign in again.');
    }
    return ServerFailure(e.toString());
  }

  static Failure _mapApp(AppException e) {
    if (e is LocationServiceDisabledException ||
        e is LocationPermissionDeniedException) {
      return const LocationFailure('Location is unavailable or denied.');
    }
    if (e is MockLocationDetectedException) {
      return const ValidationFailure(
        'Mock location detected.',
        ValidationReason.mockLocation,
      );
    }
    if (e is CameraPermissionDeniedException) {
      return const PermissionFailure('Camera permission is required.');
    }
    if (e is FaceNotDetectedException || e is MultipleFacesDetectedException) {
      return FaceFailure(e.message);
    }
    if (e is StorageUploadException) {
      return StorageFailure(e.message);
    }
    return UnknownFailure(e.message);
  }
}
