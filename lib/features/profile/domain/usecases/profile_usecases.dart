import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';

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
        phone: input.phone,
        position: input.position,
        avatarUrl: input.avatarUrl,
      );
}

class ChangePassword {
  const ChangePassword(this._repository);
  final ProfileRepository _repository;

  Future<Either<Failure, void>> call({
    required String currentPassword,
    required String newPassword,
  }) async => _repository.changePassword(
    currentPassword: currentPassword,
    newPassword: newPassword,
  );
}

class LogoutUser {
  const LogoutUser(this._repository);
  final ProfileRepository _repository;

  Future<Either<Failure, void>> call() async => _repository.logout();
}

@immutable
class UpdateProfileInput {
  const UpdateProfileInput({
    required this.fullName,
    required this.phone,
    required this.position,
    this.avatarUrl,
  });

  final String fullName;
  final String phone;
  final String position;
  final String? avatarUrl;
}
