import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../services/secure_storage_service.dart';
import '../../../../services/supabase_service.dart';
import '../datasources/auth_remote_datasource.dart';
import '../repositories/auth_repository_impl.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/auth_usecases.dart';

/// Infrastructure provider for the Supabase facade.
final Provider<AuthRemoteDataSource> authRemoteDataSourceProvider =
    Provider<AuthRemoteDataSource>(
      (Ref ref) => AuthRemoteDataSource(
        supabase: ref.watch(supabaseServiceProvider),
        secureStorage: ref.watch(secureStorageServiceProvider),
      ),
    );

/// Concrete repository exposed as the abstract interface.
final Provider<AuthRepository> authRepositoryProvider =
    Provider<AuthRepository>((Ref ref) {
      final AuthRepositoryImpl impl = AuthRepositoryImpl(
        remote: ref.watch(authRemoteDataSourceProvider),
      );
      ref.onDispose(impl.dispose);
      return impl;
    });

/// Use case providers wired to the repository.
final Provider<SignIn> signInUseCaseProvider = Provider<SignIn>(
  (Ref ref) => SignIn(ref.watch(authRepositoryProvider)),
);
final Provider<Register> registerUseCaseProvider = Provider<Register>(
  (Ref ref) => Register(ref.watch(authRepositoryProvider)),
);
final Provider<ForgotPassword> forgotPasswordUseCaseProvider =
    Provider<ForgotPassword>(
      (Ref ref) => ForgotPassword(ref.watch(authRepositoryProvider)),
    );
final Provider<RestoreSession> restoreSessionUseCaseProvider =
    Provider<RestoreSession>(
      (Ref ref) => RestoreSession(ref.watch(authRepositoryProvider)),
    );
final Provider<SignOut> signOutUseCaseProvider = Provider<SignOut>(
  (Ref ref) => SignOut(ref.watch(authRepositoryProvider)),
);
