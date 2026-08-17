import 'package:dartz/dartz.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failures.dart';
import '../../data/providers/auth_data_providers.dart';
import '../../domain/entities/profile.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/auth_usecases.dart';

/// Currently-authenticated profile. `null` when signed out.
final AsyncNotifierProvider<AuthController, Profile?> authControllerProvider =
    AsyncNotifierProvider<AuthController, Profile?>(AuthController.new);

/// Resolved user profile (or null when signed out).
final Provider<AsyncValue<Profile?>> currentProfileProvider =
    Provider<AsyncValue<Profile?>>(
      (Ref ref) => ref.watch(authControllerProvider),
    );

/// Convenience selector for the current profile (sync read of AsyncValue).
final Provider<Profile?> currentProfileSelectorProvider = Provider<Profile?>(
  (Ref ref) => ref.watch(authControllerProvider).valueOrNull,
);

class AuthController extends AsyncNotifier<Profile?> {
  @override
  Future<Profile?> build() async {
    // Touch the data source so it is initialised eagerly.
    ref.watch(authRemoteDataSourceProvider);
    // Attempt to restore the session on app boot. The result becomes the
    // initial AsyncValue.data — splash then routes by role.
    final RestoreSession restore = ref.read(restoreSessionUseCaseProvider);
    final result = await restore().timeout(
      const Duration(seconds: 5),
      onTimeout: () => const Left<Failure, Profile?>(
        NetworkFailure('Session restore timed out.'),
      ),
    );
    return result.fold((failure) {
      if (failure is NetworkFailure) {
        throw failure;
      }
      return null;
    }, (profile) => profile);
  }

  Future<void> signIn(String email, String password) async {
    final SignIn signIn = ref.read(signInUseCaseProvider);
    state = const AsyncValue<Profile?>.loading();
    final result = await signIn(email, password);
    result.fold(
      (failure) =>
          state = AsyncValue<Profile?>.error(failure, StackTrace.current),
      (profile) => state = AsyncValue<Profile?>.data(profile),
    );
  }

  Future<void> register(RegisterInput input) async {
    final Register register = ref.read(registerUseCaseProvider);
    state = const AsyncValue<Profile?>.loading();
    final result = await register(input);
    result.fold(
      (failure) =>
          state = AsyncValue<Profile?>.error(failure, StackTrace.current),
      (_) {
        // Registration succeeded — keep state as null until email is verified
        // and user signs in. The UI will navigate to a "verify your email"
        // screen via router redirect.
        state = const AsyncValue<Profile?>.data(null);
      },
    );
  }

  Future<void> forgotPassword(String email) async {
    final ForgotPassword forgot = ref.read(forgotPasswordUseCaseProvider);
    final result = await forgot(email);
    // Surface rate-limit / network errors so the UI can show a message.
    // Other errors are swallowed to prevent email enumeration (PRD §10.4).
    result.fold(
      (failure) {
        if (failure is! AuthFailure || !failure.message.contains('Tunggu')) {
          // Non-rate-limit failures are swallowed for privacy.
          return;
        }
        throw failure;
      },
      (_) {},
    );
  }

  Future<void> signOut() async {
    final SignOut signOut = ref.read(signOutUseCaseProvider);
    await signOut();
    state = const AsyncValue<Profile?>.data(null);
  }
}
