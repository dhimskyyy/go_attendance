import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/constants/enums.dart';
import 'package:go_attendance/core/error/failures.dart';
import 'package:go_attendance/features/auth/domain/entities/profile.dart';
import 'package:go_attendance/features/auth/domain/repositories/auth_repository.dart';
import 'package:go_attendance/features/auth/domain/usecases/auth_usecases.dart';

import '../../helpers/fake_auth_repository.dart';

void main() {
  group('SignIn use case', () {
    test('returns Right(Profile) on success', () async {
      final FakeAuthRepository repo = FakeAuthRepository()
        ..signInResult = Right<Failure, Profile>(sampleProfile());
      final SignIn useCase = SignIn(repo);

      final result = await useCase('sari@example.com', 'secret123');

      expect(result.isRight(), isTrue);
      result.fold(
        (l) => fail('expected Right'),
        (r) => expect(r.email, 'sari@example.com'),
      );
      expect(repo.lastSignInEmail, 'sari@example.com');
      expect(repo.lastSignInPassword, 'secret123');
    });

    test('forwards repository failures (invalid credentials)', () async {
      const Failure failure = ValidationFailure(
        'Invalid email or password.',
        ValidationReason.invalidCredentials,
      );
      final FakeAuthRepository repo = FakeAuthRepository()
        ..signInResult = const Left<Failure, Profile>(failure);
      final SignIn useCase = SignIn(repo);

      final result = await useCase('a@b.com', 'wrong');

      expect(result, const Left<Failure, Profile>(failure));
    });

    test('forwards NetworkFailure', () async {
      const Failure failure = NetworkFailure('offline');
      final FakeAuthRepository repo = FakeAuthRepository()
        ..signInResult = const Left<Failure, Profile>(failure);
      final SignIn useCase = SignIn(repo);

      final result = await useCase('a@b.com', 'secret');

      expect(result.isLeft(), isTrue);
    });
  });

  group('Register use case', () {
    test('forwards all input fields to the repository', () async {
      final FakeAuthRepository repo = FakeAuthRepository()
        ..registerResult = const Right<Failure, Unit>(unit);
      final Register useCase = Register(repo);

      const input = RegisterInput(
        fullName: 'Sari',
        email: 'sari@example.com',
        password: 'password123',
        nip: '12345',
        phone: '+6281234567890',
        schoolId: 'school-1',
      );
      final result = await useCase(input);

      expect(result.isRight(), isTrue);
      expect(repo.lastRegisterInput?.fullName, 'Sari');
      expect(repo.lastRegisterInput?.schoolId, 'school-1');
      expect(repo.lastRegisterInput?.nip, '12345');
    });

    test('surfaces ValidationFailure(weakPassword)', () async {
      const Failure failure = ValidationFailure(
        'Weak password',
        ValidationReason.weakPassword,
      );
      final FakeAuthRepository repo = FakeAuthRepository()
        ..registerResult = const Left<Failure, Unit>(failure);
      final Register useCase = Register(repo);

      final result = await useCase(
        const RegisterInput(
          fullName: 'S',
          email: 'a@b.com',
          password: 'x',
          nip: '1',
          phone: '1',
          schoolId: 's',
        ),
      );

      expect(result, const Left<Failure, Unit>(failure));
    });
  });

  group('ForgotPassword use case', () {
    test('returns Right(unit) and forwards email', () async {
      final FakeAuthRepository repo = FakeAuthRepository()
        ..forgotResult = const Right<Failure, Unit>(unit);
      final ForgotPassword useCase = ForgotPassword(repo);

      final result = await useCase('a@b.com');

      expect(result.isRight(), isTrue);
      expect(repo.lastForgotEmail, 'a@b.com');
    });

    test(
      'does not reveal whether email is registered on validation errors',
      () async {
        // PRD §10.4 / §18.1 AC-AUTH-4: generic success even when the email
        // is unknown. The repository is responsible for swallowing such
        // failures; the use case just passes through.
        final FakeAuthRepository repo = FakeAuthRepository()
          ..forgotResult = const Right<Failure, Unit>(unit);
        final ForgotPassword useCase = ForgotPassword(repo);

        final result = await useCase('unknown@example.com');

        expect(result.isRight(), isTrue);
      },
    );
  });

  group('RestoreSession use case', () {
    test('returns Right(null) when no session is available', () async {
      final FakeAuthRepository repo = FakeAuthRepository()
        ..restoreResult = const Right<Failure, Profile?>(null);
      final RestoreSession useCase = RestoreSession(repo);

      final result = await useCase();

      expect(result.isRight(), isTrue);
      result.fold((l) => fail('expected Right'), (r) => expect(r, isNull));
    });

    test('returns Right(profile) when session exists', () async {
      final FakeAuthRepository repo = FakeAuthRepository()
        ..restoreResult = Right<Failure, Profile?>(sampleProfile());
      final RestoreSession useCase = RestoreSession(repo);

      final result = await useCase();

      expect(result.isRight(), isTrue);
    });
  });

  group('SignOut use case', () {
    test('returns Right(unit)', () async {
      final FakeAuthRepository repo = FakeAuthRepository()
        ..signOutResult = const Right<Failure, Unit>(unit);
      final SignOut useCase = SignOut(repo);

      final result = await useCase();

      expect(result.isRight(), isTrue);
    });
  });

  group('Profile role round-trip', () {
    test('sampleProfile defaults to teacher', () {
      expect(sampleProfile().role, UserRole.teacher);
    });

    test('sampleProfile can be admin', () {
      expect(sampleProfile(role: UserRole.admin).role, UserRole.admin);
    });
  });
}
