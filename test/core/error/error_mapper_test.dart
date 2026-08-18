import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/error/error_mapper.dart';
import 'package:go_attendance/core/error/failures.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('ErrorMapper.toFailure', () {
    test('returns same Failure when input is already a Failure', () {
      const Failure input = NetworkFailure('offline');
      expect(ErrorMapper.toFailure(input), same(input));
    });

    test('maps AuthException with invalid credentials', () {
      final Failure f = ErrorMapper.toFailure(
        const AuthException('Invalid login credentials'),
      );
      expect(f, isA<ValidationFailure>());
      expect(
        (f as ValidationFailure).reason,
        ValidationReason.invalidCredentials,
      );
    });

    test('maps AuthException with email-already-in-use', () {
      final Failure f = ErrorMapper.toFailure(
        const AuthException('User already registered'),
      );
      expect(f, isA<ValidationFailure>());
      expect((f as ValidationFailure).reason, ValidationReason.emailInUse);
    });

    test('maps AuthException with weak password', () {
      final Failure f = ErrorMapper.toFailure(
        const AuthException('Password should be at least 6 characters'),
      );
      expect(f, isA<ValidationFailure>());
      expect((f as ValidationFailure).reason, ValidationReason.weakPassword);
    });

    test('maps generic AuthException to AuthFailure', () {
      final Failure f = ErrorMapper.toFailure(
        const AuthException('Something exploded'),
      );
      expect(f, isA<AuthFailure>());
      expect(f.message, 'Something exploded');
    });

    test('maps PostgrestException duplicate (23505) to ValidationFailure', () {
      final Failure f = ErrorMapper.toFailure(
        PostgrestException(message: 'dup', code: '23505'),
      );
      expect(f, isA<ValidationFailure>());
      expect((f as ValidationFailure).reason, ValidationReason.duplicate);
    });

    test('maps PostgrestException TOO_EARLY raise', () {
      final Failure f = ErrorMapper.toFailure(
        PostgrestException(message: 'TOO_EARLY', code: 'P0001'),
      );
      expect(f, isA<ValidationFailure>());
      expect((f as ValidationFailure).reason, ValidationReason.tooEarly);
    });

    test('maps PostgrestException DUPLICATE raise', () {
      final Failure f = ErrorMapper.toFailure(
        PostgrestException(message: 'DUPLICATE', code: 'P0001'),
      );
      expect((f as ValidationFailure).reason, ValidationReason.duplicate);
    });

    test('maps PostgrestException HOLIDAY raise', () {
      final Failure f = ErrorMapper.toFailure(
        PostgrestException(message: 'HOLIDAY', code: 'P0001'),
      );
      expect((f as ValidationFailure).reason, ValidationReason.holiday);
    });

    test('maps PostgrestException CHECKOUT_TOO_EARLY raise', () {
      final Failure f = ErrorMapper.toFailure(
        PostgrestException(message: 'CHECKOUT_TOO_EARLY', code: 'P0001'),
      );
      expect((f as ValidationFailure).reason, ValidationReason.tooLate);
    });

    test('maps PostgrestException NO_CHECKIN raise', () {
      final Failure f = ErrorMapper.toFailure(
        PostgrestException(message: 'NO_CHECKIN', code: 'P0001'),
      );
      expect((f as ValidationFailure).reason, ValidationReason.noCheckIn);
    });

    test('maps PostgrestException OUT_OF_RANGE raise', () {
      final Failure f = ErrorMapper.toFailure(
        PostgrestException(message: 'OUT_OF_RANGE', code: 'P0001'),
      );
      expect(f, isA<ValidationFailure>());
      expect((f as ValidationFailure).reason, ValidationReason.outOfRange);
      expect(f.message, 'Anda berada di luar jangkauan, mohon coba lagi');
    });

    test('maps PostgrestException RLS denial', () {
      final Failure f = ErrorMapper.toFailure(
        PostgrestException(message: 'permission denied', code: '42501'),
      );
      expect(f, isA<AuthFailure>());
    });

    test('maps PostgrestException with unknown code to ServerFailure', () {
      final Failure f = ErrorMapper.toFailure(
        PostgrestException(message: 'kaboom', code: 'XX999'),
      );
      expect(f, isA<ServerFailure>());
    });

    test('maps StorageException to StorageFailure', () {
      final Failure f = ErrorMapper.toFailure(
        const StorageException('upload failed'),
      );
      expect(f, isA<StorageFailure>());
    });

    test('maps SocketException to NetworkFailure', () {
      final Failure f = ErrorMapper.toFailure(
        Exception('SocketException: connection refused'),
      );
      expect(f, isA<NetworkFailure>());
    });

    test('maps unknown exception to UnknownFailure', () {
      final Failure f = ErrorMapper.toFailure(StateError('boom'));
      expect(f, isA<UnknownFailure>());
    });

    test('maps FunctionsHttpException admin forbidden to AuthFailure', () {
      final Failure f = ErrorMapper.toFailure(
        const FunctionsHttpException(
          status: 403,
          details: <String, dynamic>{'error': 'Admin role required'},
        ),
      );
      expect(f, isA<AuthFailure>());
    });

    test('maps FunctionsHttpException cross-school to AuthFailure', () {
      final Failure f = ErrorMapper.toFailure(
        const FunctionsHttpException(
          status: 403,
          details: <String, dynamic>{'error': 'Cross-school access denied'},
        ),
      );
      expect(f, isA<AuthFailure>());
    });

    test('maps FunctionsHttpException 404 to ServerFailure', () {
      final Failure f = ErrorMapper.toFailure(
        const FunctionsHttpException(
          status: 404,
          details: <String, dynamic>{'error': 'Photo not found'},
        ),
      );
      expect(f, isA<ServerFailure>());
    });

    test('maps FunctionsHttpException generic error to ServerFailure', () {
      final Failure f = ErrorMapper.toFailure(
        const FunctionsHttpException(
          status: 500,
          details: <String, dynamic>{'error': 'insert failed'},
        ),
      );
      expect(f, isA<ServerFailure>());
    });

    test('maps FunctionsHttpException 401 to AuthFailure', () {
      final Failure f = ErrorMapper.toFailure(
        const FunctionsHttpException(status: 401),
      );
      expect(f, isA<AuthFailure>());
    });
  });
}
