import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

import '../../../../core/config/app_constants.dart';
import '../models/attendance_history_model.dart';

abstract interface class HistoryLocalDataSource {
  Future<List<AttendanceHistoryModel>?> getCachedHistory({
    required String cacheKey,
  });

  Future<void> cacheHistory({
    required String cacheKey,
    required List<AttendanceHistoryModel> items,
  });

  Future<void> clearHistoryCache();
}

class HistoryLocalDataSourceImpl implements HistoryLocalDataSource {
  HistoryLocalDataSourceImpl()
    : _box = Hive.box<String>(AppConstants.historyBox);

  final Box<String> _box;

  @override
  Future<List<AttendanceHistoryModel>?> getCachedHistory({
    required String cacheKey,
  }) async {
    try {
      final String? jsonString = _box.get(cacheKey);
      if (jsonString == null) return null;

      final List<dynamic> decoded = jsonDecode(jsonString) as List<dynamic>;
      return decoded
          .cast<Map<String, dynamic>>()
          .map(AttendanceHistoryModel.fromJson)
          .toList();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> cacheHistory({
    required String cacheKey,
    required List<AttendanceHistoryModel> items,
  }) async {
    try {
      final List<Map<String, dynamic>> jsonList = items
          .map((item) => item.toJson())
          .toList();
      await _box.put(cacheKey, jsonEncode(jsonList));
    } catch (_) {
      // Silently fail cache write
    }
  }

  @override
  Future<void> clearHistoryCache() async {
    try {
      await _box.clear();
    } catch (_) {
      // Silently fail
    }
  }
}
