import 'package:dartz/dartz.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/utils/logger.dart';
import '../../../auth/domain/entities/profile.dart';
import '../../data/providers/profile_data_providers.dart';
import '../../domain/usecases/profile_usecases.dart';

class EditProfileNotifier extends AutoDisposeAsyncNotifier<void> {
  @override
  Future<void> build() async => null;

  Future<void> updateProfile({
    required String fullName,
    required String phone,
    required String position,
    required XFile? avatarFile,
  }) async {
    state = const AsyncValue.loading();

    try {
      String? avatarUrl;
      if (avatarFile != null) {
        final bytes = await avatarFile.readAsBytes();
        final uploadResult = await ref
            .read(uploadAvatarUseCaseProvider)
            .call(bytes: bytes);

        avatarUrl = uploadResult.fold((failure) => null, (url) => url);
      }

      final result = await ref
          .read(updateProfileUseCaseProvider)
          .call(
            UpdateProfileInput(
              fullName: fullName,
              phone: phone,
              position: position,
              avatarUrl: avatarUrl,
            ),
          );

      state = result.fold(
        (failure) => AsyncValue.error(failure, StackTrace.current),
        (_) => const AsyncValue.data(null),
      );
    } catch (e, st) {
      AppLogger.error('edit_profile', e, st);
      state = AsyncValue.error(e, st);
    }
  }
}

final editProfileControllerProvider =
    AsyncNotifierProvider.autoDispose<EditProfileNotifier, void>(
      EditProfileNotifier.new,
    );

final uploadAvatarUseCaseProvider = Provider((ref) {
  return _UploadAvatarUseCase(ref.watch(profileRepositoryProvider));
});

final updateProfileUseCaseProvider = Provider((ref) {
  return UpdateProfile(ref.watch(profileRepositoryProvider));
});

class _UploadAvatarUseCase {
  _UploadAvatarUseCase(this._repository);
  final dynamic _repository;

  Future<Either<Failure, String>> call({required List<int> bytes}) async {
    try {
      return await _repository.uploadAvatar(
        userId: 'current_user',
        bytes: bytes,
      );
    } catch (e, st) {
      AppLogger.error('upload_avatar', e, st);
      return Left(ServerFailure(e.toString()));
    }
  }
}
