import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/profile.dart';
import '../repositories/auth_repository.dart';

class SignIn {
  const SignIn(this._repo);
  final AuthRepository _repo;

  Future<Either<Failure, Profile>> call(String email, String password) =>
      _repo.signIn(email, password);
}

class Register {
  const Register(this._repo);
  final AuthRepository _repo;

  Future<Either<Failure, Unit>> call(RegisterInput input) =>
      _repo.register(input);
}

class ForgotPassword {
  const ForgotPassword(this._repo);
  final AuthRepository _repo;

  Future<Either<Failure, Unit>> call(String email) =>
      _repo.forgotPassword(email);
}

class RestoreSession {
  const RestoreSession(this._repo);
  final AuthRepository _repo;

  Future<Either<Failure, Profile?>> call() => _repo.restoreSession();
}

class SignOut {
  const SignOut(this._repo);
  final AuthRepository _repo;

  Future<Either<Failure, Unit>> call() => _repo.signOut();
}
