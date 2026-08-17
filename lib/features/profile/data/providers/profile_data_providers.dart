import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../services/cache_service.dart';
import '../../../../services/supabase_service.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../domain/usecases/profile_usecases.dart';
import '../datasources/profile_remote_datasource.dart';
import '../repositories/profile_repository_impl.dart';

final profileRemoteDataSourceProvider = Provider<ProfileDataSource>(
  (ref) => ProfileRemoteDataSource(
    supabase: ref.watch(supabaseServiceProvider),
  ),
);

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepositoryImpl(
    remote: ref.watch(profileRemoteDataSourceProvider),
    cache: ref.watch(cacheServiceProvider),
  ),
);

final profileFutureProvider = FutureProvider((ref) async {
  final result = await ref.watch(profileRepositoryProvider).getProfile();
  return result.fold((failure) => throw failure, (profile) => profile);
});

final logoutUseCaseProvider = Provider((ref) {
  return LogoutUser(ref.watch(profileRepositoryProvider));
});

final schoolNameProvider = FutureProvider.family<String?, String>((ref, schoolId) async {
  final supabase = ref.watch(supabaseServiceProvider);
  try {
    final rows = await supabase
        .table('schools')
        .select('name')
        .eq('id', schoolId)
        .limit(1);
    if (rows.isEmpty) return null;
    return rows.first['name'] as String;
  } catch (_) {
    return null;
  }
});
