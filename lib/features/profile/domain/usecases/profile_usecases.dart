import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../../../auth/domain/entities/profile.dart';
import '../repositories/profile_repository.dart';

class GetProfile {
  const GetProfile(this._repository);
  final ProfileRepository _repository;

  Future<Either<Failure, Profile>> call() async => _repository.getProfile();
}

class UpdateProfile {
  const UpdateProfile(this._repository);
  final ProfileRepository _repository;

  Future<Either<Failure, Profile>> call(UpdateProfileInput input) async =>
      _repository.updateProfile(
        fullName: input.fullName,
        nip: input.nip,
        phone: input.phone,
        position: input.position,
        avatarUrl: input.avatarUrl,
      );
}

class ChangePassword {
  const ChangePassword(this._repository);
  final ProfileRepository _repository;

  Future<Either<Failure, void>> call({
    required String newPassword,
  }) async => _repository.changePassword(
    newPassword: newPassword,
  );
}

class LogoutUser {
  const LogoutUser(this._repository);
  final ProfileRepository _repository;

  Future<Either<Failure, void>> call() async => _repository.logout();
}

class UpdateProfileInput {
  const UpdateProfileInput({
    required this.fullName,
    required this.nip,
    required this.phone,
    required this.position,
    this.avatarUrl,
  });

  final String fullName;
  final String nip;
  final String phone;
  final String position;
  final String? avatarUrl;
}
