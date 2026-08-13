import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../services/supabase_service.dart';
import '../datasources/history_local_datasource.dart';
import '../datasources/history_remote_datasource.dart';
import '../repositories/history_repository_impl.dart';
import '../../domain/repositories/history_repository.dart';

final historyRemoteDataSourceProvider = Provider<HistoryDataSource>(
  (ref) =>
      HistoryRemoteDataSource(supabase: ref.watch(supabaseServiceProvider)),
);

final historyLocalDataSourceProvider = Provider<HistoryLocalDataSource>(
  (ref) => HistoryLocalDataSourceImpl(),
);

final historyRepositoryProvider = Provider<HistoryRepository>(
  (ref) => HistoryRepositoryImpl(
    remote: ref.watch(historyRemoteDataSourceProvider),
    local: ref.watch(historyLocalDataSourceProvider),
  ),
);
