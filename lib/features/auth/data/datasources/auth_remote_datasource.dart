import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../../services/secure_storage_service.dart';
import '../../../../services/supabase_service.dart';
import '../models/profile_model.dart';

/// Wraps Supabase Auth + the `profiles` table.
///
/// No business logic, no Flutter, no domain types — DTOs and SDK primitives
/// only. The repository layer maps failures and converts to entities.
class AuthRemoteDataSource {
  AuthRemoteDataSource({
    required SupabaseService supabase,
    required SecureStorageService secureStorage,
  }) : _supabase = supabase,
       _secureStorage = secureStorage;

  final SupabaseService _supabase;
  final SecureStorageService _secureStorage;

  // ============================================================
  // Auth primitives
  // ============================================================

  Future<ProfileModel> signIn({
    required String email,
    required String password,
  }) async {
    final sb.AuthResponse response = await _supabase.auth.signInWithPassword(
      email: email,
      password: password,
    );
    final sb.User? user = response.user;
    if (user == null) {
      throw const sb.AuthException('Sign-in returned no user.');
    }
    await _mirrorTokens(response.session);
    return _fetchProfile(user.id);
  }

  Future<void> register({
    required String email,
    required String password,
    required Map<String, dynamic> userMeta,
  }) async {
    final sb.AuthResponse response = await _supabase.auth.signUp(
      email: email,
      password: password,
      data: userMeta,
    );
    await _mirrorTokens(response.session);
  }

  Future<void> forgotPassword({required String email}) async {
    const String redirectTo = 'com.goattendance.goattendance://reset-password';
    await _supabase.auth.resetPasswordForEmail(
      email,
      redirectTo: redirectTo,
    );
  }

  Future<void> signOut() async {
    await _supabase.auth.signOut();
    await _secureStorage.clear();
  }

  /// Restores the session using Supabase's persisted session. Falls back to
  /// the Keychain-mirrored refresh token if the SDK has no current session.
  Future<ProfileModel?> restoreSession() async {
    sb.Session? session = _supabase.auth.currentSession;

    session ??= await _refreshFromKeychain();

    if (session == null) return null;
    await _mirrorTokens(session);

    final sb.User user = session.user;
    try {
      return await _fetchProfile(user.id);
    } on sb.PostgrestException {
      // Profile row may not exist yet (email not verified). Return a
      // partial profile so the app can show a "verify your email" hint.
      return ProfileModel(
        id: user.id,
        schoolId: '',
        role: 'teacher',
        fullName: (user.userMetadata?['full_name'] as String?) ?? '',
        email: user.email ?? '',
      );
    }
  }

  /// Stream of auth state changes emitted by Supabase.
  Stream<sb.AuthState> authChanges() => _supabase.auth.onAuthStateChange;

  // ============================================================
  // Profile table
  // ============================================================

  Future<ProfileModel> _fetchProfile(String userId) async {
    final List<Map<String, dynamic>> rows = await _supabase
        .table('profiles')
        .select()
        .eq('id', userId)
        .limit(1);
    if (rows.isEmpty) {
      throw sb.PostgrestException(
        message: 'Profile not found for user $userId.',
        code: 'PGRST116',
      );
    }
    return ProfileModel.fromJson(rows.first);
  }

  Future<ProfileModel> updateProfile({
    required String userId,
    required Map<String, dynamic> patch,
  }) async {
    final List<Map<String, dynamic>> rows = await _supabase
        .table('profiles')
        .update(patch)
        .eq('id', userId)
        .select();
    if (rows.isEmpty) {
      throw sb.PostgrestException(
        message: 'Profile update returned no rows.',
        code: 'PGRST116',
      );
    }
    return ProfileModel.fromJson(rows.first);
  }

  /// Fetches the list of schools the teacher can register under.
  Future<List<SchoolOption>> listSchools({String? query}) async {
    final dynamic builder = _supabase
        .table('schools')
        .select('id, name, address')
        .order('name');
    final List<Map<String, dynamic>> rows = query == null || query.isEmpty
        ? await builder
        : await builder.ilike('name', '%$query%');
    return rows.map(SchoolOption.fromJson).toList(growable: false);
  }

  // ============================================================
  // Token mirroring + refresh fallback
  // ============================================================

  Future<void> _mirrorTokens(sb.Session? session) async {
    if (session == null) {
      await _secureStorage.clear();
      return;
    }
    await _secureStorage.writeToken(
      accessToken: session.accessToken,
      refreshToken: session.refreshToken ?? '',
    );
  }

  /// Tries to refresh using the Keychain-mirrored refresh token.
  /// Concurrent calls share a single in-flight refresh (TDD §8.2).
  Future<sb.Session?> _refreshFromKeychain() {
    final Future<sb.Session?>? inflight = _inflightRefresh;
    if (inflight != null) return inflight;

    final Completer<sb.Session?> completer = Completer<sb.Session?>();
    _inflightRefresh = completer.future;
    _doRefresh()
        .then((sb.Session? s) {
          if (!completer.isCompleted) {
            completer.complete(s);
          }
          _inflightRefresh = null;
        })
        .catchError((Object e) {
          if (!completer.isCompleted) {
            completer.complete(null);
          }
          _inflightRefresh = null;
        });
    return completer.future;
  }

  Future<sb.Session?>? _inflightRefresh;

  Future<sb.Session?> _doRefresh() async {
    final ({String access, String refresh})? tokens = await _secureStorage
        .readTokens();
    if (tokens == null) return null;
    try {
      final sb.AuthResponse response = await _supabase.client.auth
          .refreshSession(tokens.refresh);
      final sb.Session? s = response.session;
      if (s == null) {
        await _secureStorage.clear();
        return null;
      }
      await _mirrorTokens(s);
      return s;
    } on sb.AuthException {
      await _secureStorage.clear();
      return null;
    }
  }
}

/// Lightweight DTO for the school dropdown on Register.
class SchoolOption {
  const SchoolOption({required this.id, required this.name, this.address});

  factory SchoolOption.fromJson(Map<String, dynamic> json) => SchoolOption(
    id: json['id'] as String,
    name: (json['name'] as String?) ?? '',
    address: json['address'] as String?,
  );

  final String id;
  final String name;
  final String? address;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is SchoolOption && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
