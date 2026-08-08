import 'package:dartz/dartz.dart';
import 'package:go_attendance/core/constants/enums.dart';
import 'package:go_attendance/core/error/failures.dart';
import 'package:go_attendance/features/auth/domain/entities/profile.dart';
import 'package:go_attendance/features/auth/domain/repositories/auth_repository.dart';

/// Fake AuthRepository for use cases tests.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({
    this.signInResult,
    this.registerResult,
    this.forgotResult,
    this.restoreResult,
    this.signOutResult,
    this.authStream,
    this.delay = Duration.zero,
  });

  Either<Failure, Profile>? signInResult;
  Either<Failure, Unit>? registerResult;
  Either<Failure, Unit>? forgotResult;
  Either<Failure, Profile?>? restoreResult;
  Either<Failure, Unit>? signOutResult;
  Stream<Profile?>? authStream;
  Duration delay;

  String? lastSignInEmail;
  String? lastSignInPassword;
  RegisterInput? lastRegisterInput;
  String? lastForgotEmail;

  @override
  Future<Either<Failure, Profile>> signIn(String email, String password) async {
    lastSignInEmail = email;
    lastSignInPassword = password;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    return signInResult ??
        const Left<Failure, Profile>(
          AuthFailure('signInResult not configured'),
        );
  }

  @override
  Future<Either<Failure, Unit>> register(RegisterInput input) async {
    lastRegisterInput = input;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    return registerResult ?? const Right<Failure, Unit>(unit);
  }

  @override
  Future<Either<Failure, Unit>> forgotPassword(String email) async {
    lastForgotEmail = email;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    return forgotResult ?? const Right<Failure, Unit>(unit);
  }

  @override
  Future<Either<Failure, Profile?>> restoreSession() async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    return restoreResult ?? const Right<Failure, Profile?>(null);
  }

  @override
  Future<Either<Failure, Unit>> signOut() async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    return signOutResult ?? const Right<Failure, Unit>(unit);
  }

  @override
  Stream<Profile?> authChanges() =>
      authStream ?? const Stream<Profile?>.empty();
}

/// Sample profile used in tests.
Profile sampleProfile({UserRole role = UserRole.teacher}) => Profile(
      id: 'user-1',
      schoolId: 'school-1',
      role: role,
      fullName: 'Sari Test',
      email: 'sari@example.com',
      nip: '12345',
    );
