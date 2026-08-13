import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/utils/logger.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/providers/history_data_providers.dart';
import '../../domain/entities/attendance_history_item.dart';
import '../../domain/repositories/history_repository.dart';
import '../../domain/usecases/get_history.dart';
import '../../domain/value_objects/history_range.dart';

class HistoryNotifier
    extends
        AutoDisposeFamilyAsyncNotifier<
          List<AttendanceHistoryItem>,
          HistoryRange
        > {
  @override
  FutureOr<List<AttendanceHistoryItem>> build(HistoryRange arg) async {
    return _loadHistory();
  }

  Future<List<AttendanceHistoryItem>> _loadHistory() async {
    final profile = ref.read(currentProfileSelectorProvider);
    if (profile == null) {
      throw const ValidationFailure(
        'No active profile',
        ValidationReason.noCheckIn,
      );
    }

    final GetHistory useCase = GetHistory(ref.read(historyRepositoryProvider));
    final result = await useCase(range: arg, teacherId: profile.id, limit: 50);

    return result.fold((failure) {
      AppLogger.error('history.load', failure, StackTrace.current);
      throw failure;
    }, (data) => data.$1);
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _loadHistory());
  }
}

final historyNotifierProvider = AsyncNotifierProvider.autoDispose
    .family<HistoryNotifier, List<AttendanceHistoryItem>, HistoryRange>(
      HistoryNotifier.new,
    );
