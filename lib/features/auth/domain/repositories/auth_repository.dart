import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/profile.dart';

class RegisterInput {
  const RegisterInput({
    required this.fullName,
    required this.email,
    required this.password,
    required this.nip,
    required this.phone,
    required this.schoolId,
  });

  final String fullName;
  final String email;
  final String password;
  final String nip;
  final String phone;
  final String schoolId;
}

abstract interface class AuthRepository {
  Future<Either<Failure, Profile>> signIn(String email, String password);
  Future<Either<Failure, Unit>> register(RegisterInput input);
  Future<Either<Failure, Unit>> forgotPassword(String email);
  Future<Either<Failure, Profile?>> restoreSession();
  Future<Either<Failure, Unit>> signOut();
  Stream<Profile?> authChanges();
}
