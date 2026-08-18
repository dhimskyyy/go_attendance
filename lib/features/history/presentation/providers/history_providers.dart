import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/utils/logger.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/providers/history_data_providers.dart';
import '../../domain/entities/attendance_history_item.dart';
import '../../domain/usecases/get_history.dart';
import '../../domain/value_objects/history_range.dart';

class HistoryState {
  const HistoryState({required this.items, required this.hasMore});

  final List<AttendanceHistoryItem> items;
  final bool hasMore;

  HistoryState copyWith({List<AttendanceHistoryItem>? items, bool? hasMore}) =>
      HistoryState(
        items: items ?? this.items,
        hasMore: hasMore ?? this.hasMore,
      );
}

class HistoryNotifier
    extends AutoDisposeFamilyAsyncNotifier<HistoryState, HistoryRange> {
  String? _nextCursor;

  @override
  FutureOr<HistoryState> build(HistoryRange arg) async {
    _nextCursor = null;
    return _loadFirstPage();
  }

  Future<HistoryState> _loadFirstPage() async {
    final profile = ref.read(currentProfileSelectorProvider);
    if (profile == null) {
      throw const ValidationFailure(
        'No active profile',
        ValidationReason.noCheckIn,
      );
    }

    final GetHistory useCase = GetHistory(ref.read(historyRepositoryProvider));
    final result = await useCase(range: arg, teacherId: profile.id, limit: 20);

    return result.fold(
      (failure) {
        AppLogger.error('history.load_first_page', failure, StackTrace.current);
        throw failure;
      },
      (data) {
        _nextCursor = data.$2 ? '20' : null;
        return HistoryState(items: data.$1, hasMore: data.$2);
      },
    );
  }

  Future<void> loadMore() async {
    if (_nextCursor == null) return;
    if (state case AsyncData(:final value)) {
      final profile = ref.read(currentProfileSelectorProvider);
      if (profile == null) return;

      final GetHistory useCase = GetHistory(
        ref.read(historyRepositoryProvider),
      );
      final result = await useCase(
        range: arg,
        teacherId: profile.id,
        limit: 20,
        cursor: _nextCursor,
      );

      result.fold(
        (failure) {
          AppLogger.error('history.load_more', failure, StackTrace.current);
        },
        (data) {
          final updatedItems = [...value.items, ...data.$1];
          _nextCursor = data.$2
              ? '${value.items.length + data.$1.length}'
              : null;
          state = AsyncValue.data(
            HistoryState(items: updatedItems, hasMore: data.$2),
          );
        },
      );
    }
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _loadFirstPage());
  }
}

final historyNotifierProvider = AsyncNotifierProvider.autoDispose
    .family<HistoryNotifier, HistoryState, HistoryRange>(HistoryNotifier.new);

/// Resolves a private attendance photo storage path into a short-lived signed
/// URL so the UI can render it without exposing the raw path.
final signedPhotoUrlProvider = FutureProvider.autoDispose.family<String, String>(
  (ref, photoPath) async {
    final useCase = ref.read(historyRepositoryProvider);
    return useCase.getSignedPhotoUrl(photoPath: photoPath).then((result) {
      return result.fold(
        (failure) {
          AppLogger.error('history.signed_photo_url', failure, StackTrace.current);
          throw failure;
        },
        (url) => url,
      );
    });
  },
);
