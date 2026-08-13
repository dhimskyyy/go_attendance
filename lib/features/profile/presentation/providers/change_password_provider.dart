import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/logger.dart';
import '../../data/providers/profile_data_providers.dart';
import '../../domain/usecases/profile_usecases.dart';

class ChangePasswordNotifier extends AutoDisposeAsyncNotifier<void> {
  @override
  Future<void> build() async => null;

  Future<void> changePassword({required String newPassword}) async {
    state = const AsyncValue.loading();

    try {
      final result = await ref
          .read(changePasswordUseCaseProvider)
          .call(currentPassword: '', newPassword: newPassword);

      state = result.fold(
        (failure) => AsyncValue.error(failure, StackTrace.current),
        (_) => const AsyncValue.data(null),
      );
    } catch (e, st) {
      AppLogger.error('change_password', e, st);
      state = AsyncValue.error(e, st);
    }
  }
}

final changePasswordControllerProvider =
    AsyncNotifierProvider.autoDispose<ChangePasswordNotifier, void>(
      ChangePasswordNotifier.new,
    );

final changePasswordUseCaseProvider = Provider((ref) {
  return ChangePassword(ref.watch(profileRepositoryProvider));
});
