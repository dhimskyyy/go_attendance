import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/auth_remote_datasource.dart';
import '../../data/providers/auth_data_providers.dart';

/// Loads the school list for the Register dropdown. Family-keyed by an
/// optional search query.
final FutureProviderFamily<List<SchoolOption>, String> schoolsProvider =
    FutureProvider.family<List<SchoolOption>, String>((
      Ref ref,
      String query,
    ) async {
      final AuthRemoteDataSource remote = ref.watch(
        authRemoteDataSourceProvider,
      );
      return remote.listSchools(query: query);
    });
