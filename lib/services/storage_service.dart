import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:storage_client/storage_client.dart';

import '../core/config/app_constants.dart';
import '../core/error/exceptions.dart';
import 'supabase_service.dart';

abstract interface class StorageService {
  Future<String> uploadAttendancePhoto({
    required String teacherId,
    required DateTime attendanceDate,
    required String kind,
    required Uint8List bytes,
  });

  Future<String> uploadAvatar({
    required String userId,
    required Uint8List bytes,
  });

  Future<String> signedUrl({
    required String bucket,
    required String path,
  });
}

class SupabaseStorageService implements StorageService {
  SupabaseStorageService(this._supabase);

  final SupabaseService _supabase;

  String _formatDate(DateTime date) =>
      DateFormat('yyyy-MM-dd').format(date.toUtc());

  @override
  Future<String> uploadAttendancePhoto({
    required String teacherId,
    required DateTime attendanceDate,
    required String kind,
    required Uint8List bytes,
  }) async {
    final String path =
        '$teacherId/${_formatDate(attendanceDate)}/$kind.jpg';
    try {
      await _supabase.storage
          .from(SupabaseConfig.attendancePhotosBucket)
          .uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              upsert: true,
            ),
          )
          .timeout(AppConstants.photoUploadTimeout);
      return path;
    } catch (e) {
      throw StorageUploadException('Failed to upload attendance photo: $e');
    }
  }

  @override
  Future<String> uploadAvatar({
    required String userId,
    required Uint8List bytes,
  }) async {
    final String path = '$userId/avatar.jpg';
    try {
      await _supabase.storage
          .from(SupabaseConfig.avatarsBucket)
          .uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              upsert: true,
            ),
          );
      return path;
    } catch (e) {
      throw StorageUploadException('Failed to upload avatar: $e');
    }
  }

  @override
  Future<String> signedUrl({
    required String bucket,
    required String path,
  }) async {
    try {
      return await _supabase.storage
          .from(bucket)
          .createSignedUrl(path, 60 * 5);
    } catch (e) {
      throw StorageUploadException('Failed to create signed URL: $e');
    }
  }
}

/// DI seam — overridden in tests with fakes.
final Provider<StorageService> storageServiceProvider =
    Provider<StorageService>(
  (Ref ref) => SupabaseStorageService(ref.watch(supabaseServiceProvider)),
);
