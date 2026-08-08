import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Generic typed-box cache. Only DTOs / display payloads are cached — never
/// domain entities, so domain stays framework-free.
abstract interface class CacheService {
  Future<void> putJson(String box, String key, Map<String, dynamic> value);
  Map<String, dynamic>? getJson(String box, String key);
  Future<void> remove(String box, String key);
  Future<void> clear(String box);
}

class HiveCacheService implements CacheService {
  @override
  Future<void> putJson(
    String box,
    String key,
    Map<String, dynamic> value,
  ) async {
    final Box<String> b = Hive.box<String>(box);
    await b.put(key, jsonEncode(value));
  }

  @override
  Map<String, dynamic>? getJson(String box, String key) {
    final Box<String> b = Hive.box<String>(box);
    final String? raw = b.get(key);
    if (raw == null || raw.isEmpty) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  @override
  Future<void> remove(String box, String key) async {
    final Box<String> b = Hive.box<String>(box);
    await b.delete(key);
  }

  @override
  Future<void> clear(String box) async {
    final Box<String> b = Hive.box<String>(box);
    await b.clear();
  }
}

final Provider<CacheService> cacheServiceProvider = Provider<CacheService>(
  (Ref ref) => HiveCacheService(),
);

/// Convenience facade for the today-attendance box.
final Provider<CacheService> todayAttendanceCacheProvider = Provider<CacheService>(
  (Ref ref) => ref.watch(cacheServiceProvider),
);

/// Convenience facade for the profile box.
final Provider<CacheService> profileCacheProvider = Provider<CacheService>(
  (Ref ref) => ref.watch(cacheServiceProvider),
);
