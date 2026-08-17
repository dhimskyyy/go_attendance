import 'package:dartz/dartz.dart';

import '../../../../core/error/error_mapper.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/logger.dart';
import '../../../../services/cache_service.dart';
import '../../../auth/domain/entities/profile.dart';
import '../../domain/repositories/profile_repository.dart';
import '../datasources/profile_remote_datasource.dart';

class ProfileRepositoryImpl implements ProfileRepository {
  ProfileRepositoryImpl({
    required ProfileDataSource remote,
    required CacheService cache,
  }) : _remote = remote,
       _cache = cache;

  final ProfileDataSource _remote;
  final CacheService _cache;

  @override
  Future<Either<Failure, Profile>> getProfile() async {
    try {
      final profile = await _remote.getProfile();
      return Right<Failure, Profile>(profile.toEntity());
    } catch (e, st) {
      AppLogger.error('profile.get', e, st);
      return Left<Failure, Profile>(ErrorMapper.toFailure(e, st));
    }
  }

  @override
  Future<Either<Failure, Profile>> updateProfile({
    required String fullName,
    required String nip,
    required String phone,
    required String position,
    String? avatarUrl,
  }) async {
    try {
      final updated = await _remote.updateProfile(
        fullName: fullName,
        nip: nip,
        phone: phone,
        position: position,
        avatarUrl: avatarUrl,
      );
      return Right<Failure, Profile>(updated.toEntity());
    } catch (e, st) {
      AppLogger.error('profile.update', e, st);
      return Left<Failure, Profile>(ErrorMapper.toFailure(e, st));
    }
  }

  @override
  Future<Either<Failure, String>> uploadAvatar({
    required String userId,
    required List<int> bytes,
  }) async {
    try {
      final String path = await _remote.uploadAvatar(
        userId: userId,
        bytes: bytes,
      );
      return Right<Failure, String>(path);
    } catch (e, st) {
      AppLogger.error('profile.avatar_upload', e, st);
      return Left<Failure, String>(ErrorMapper.toFailure(e, st));
    }
  }

  @override
  Future<Either<Failure, void>> changePassword({
    required String newPassword,
  }) async {
    try {
      await _remote.changePassword(newPassword: newPassword);
      return Right<Failure, void>(null);
    } catch (e, st) {
      AppLogger.error('profile.change_password', e, st);
      return Left<Failure, void>(ErrorMapper.toFailure(e, st));
    }
  }

  @override
  Future<Either<Failure, void>> logout() async {
    try {
      await _remote.logout();
      await _cache.clear('today_attendance');
      await _cache.clear('profile');
      await _cache.clear('settings');
      return Right<Failure, void>(null);
    } catch (e, st) {
      AppLogger.error('profile.logout', e, st);
      return Left<Failure, void>(ErrorMapper.toFailure(e, st));
    }
  }
}
