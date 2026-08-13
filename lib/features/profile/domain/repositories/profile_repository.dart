import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../../../auth/domain/entities/profile.dart';

abstract interface class ProfileRepository {
  Future<Either<Failure, Profile>> getProfile();

  Future<Either<Failure, Profile>> updateProfile({
    required String fullName,
    required String phone,
    required String position,
    String? avatarUrl,
  });

  Future<Either<Failure, String>> uploadAvatar({
    required String userId,
    required List<int> bytes,
  });

  Future<Either<Failure, void>> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  Future<Either<Failure, void>> logout();
}
