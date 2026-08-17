import 'package:dartz/dartz.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/utils/logger.dart';
import '../../../../services/supabase_service.dart';
import '../../data/providers/profile_data_providers.dart';
import '../../domain/usecases/profile_usecases.dart';

class EditProfileNotifier extends AutoDisposeAsyncNotifier<void> {
  @override
  Future<void> build() async {}

  Future<void> updateProfile({
    required String fullName,
    required String nip,
    required String phone,
    required XFile? avatarFile,
  }) async {
    state = const AsyncValue.loading();

    try {
      String? avatarPath;
      if (avatarFile != null) {
        final bytes = await avatarFile.readAsBytes();
        final uploadResult = await ref
            .read(uploadAvatarUseCaseProvider)
            .call(bytes: bytes);

        avatarPath = uploadResult.fold((failure) => null, (path) => path);
      }

      final result = await ref
          .read(updateProfileUseCaseProvider)
          .call(
            UpdateProfileInput(
              fullName: fullName,
              nip: nip,
              phone: phone,
              position: 'Guru',
              avatarUrl: avatarPath,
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
  return _UploadAvatarUseCase(
    ref.watch(profileRepositoryProvider),
    ref.watch(supabaseServiceProvider),
  );
});

final updateProfileUseCaseProvider = Provider((ref) {
  return UpdateProfile(ref.watch(profileRepositoryProvider));
});

class _UploadAvatarUseCase {
  _UploadAvatarUseCase(this._repository, this._supabase);
  final dynamic _repository;
  final SupabaseService _supabase;

  Future<Either<Failure, String>> call({required List<int> bytes}) async {
    try {
      final userId = _supabase.currentUserId;
      if (userId == null) {
        return Left(ServerFailure('No authenticated user'));
      }
      return await _repository.uploadAvatar(
        userId: userId,
        bytes: bytes,
      );
    } catch (e, st) {
      AppLogger.error('upload_avatar', e, st);
      return Left(ServerFailure(e.toString()));
    }
  }
}
