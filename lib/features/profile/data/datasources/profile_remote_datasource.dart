import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../../services/storage_service.dart';
import '../../../../services/supabase_service.dart';
import '../../../auth/data/models/profile_model.dart';

abstract interface class ProfileDataSource {
  Future<ProfileModel> getProfile();

  Future<ProfileModel> updateProfile({
    required String fullName,
    required String phone,
    required String position,
    String? avatarUrl,
  });

  Future<String> uploadAvatar({
    required String userId,
    required List<int> bytes,
  });

  Future<void> changePassword({required String newPassword});

  Future<void> logout();
}

class ProfileRemoteDataSource implements ProfileDataSource {
  ProfileRemoteDataSource({
    required SupabaseService supabase,
    required StorageService storage,
  }) : _supabase = supabase,
       _storage = storage;

  final SupabaseService _supabase;
  final StorageService _storage;

  @override
  Future<ProfileModel> getProfile() async {
    final String? userId = _supabase.auth.currentUser?.id;
    if (userId == null) {
      throw Exception('No authenticated user');
    }

    final List<Map<String, dynamic>> rows = await _supabase
        .table('profiles')
        .select()
        .eq('id', userId)
        .limit(1);

    if (rows.isEmpty) {
      throw Exception('Profile not found');
    }

    return ProfileModel.fromJson(rows.first);
  }

  @override
  Future<ProfileModel> updateProfile({
    required String fullName,
    required String phone,
    required String position,
    String? avatarUrl,
  }) async {
    final String? userId = _supabase.auth.currentUser?.id;
    if (userId == null) {
      throw Exception('No authenticated user');
    }

    final Map<String, dynamic> updates = {
      'full_name': fullName,
      'phone': phone,
      'position': position,
      'updated_at': DateTime.now().toIso8601String(),
    };

    if (avatarUrl != null) {
      updates['avatar_url'] = avatarUrl;
    }

    final List<Map<String, dynamic>> rows = await _supabase
        .table('profiles')
        .update(updates)
        .eq('id', userId)
        .select();

    if (rows.isEmpty) {
      throw Exception('Profile update failed');
    }

    return ProfileModel.fromJson(rows.first);
  }

  @override
  Future<String> uploadAvatar({
    required String userId,
    required List<int> bytes,
  }) async {
    final String path = '$userId/avatar.jpg';
    await _supabase.storage
        .from('avatars')
        .uploadBinary(path, Uint8List.fromList(bytes));

    final String publicUrl = _supabase.storage
        .from('avatars')
        .getPublicUrl(path);
    return publicUrl;
  }

  @override
  Future<void> changePassword({required String newPassword}) async {
    await _supabase.auth.updateUser(sb.UserAttributes(password: newPassword));
  }

  @override
  Future<void> logout() async {
    await _supabase.auth.signOut();
  }
}
