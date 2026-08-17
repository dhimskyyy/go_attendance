import 'dart:async';

import 'package:dartz/dartz.dart';

import '../../../../core/error/error_mapper.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/logger.dart';
import '../../domain/entities/profile.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_datasource.dart';
import '../models/profile_model.dart';

/// Concrete implementation of [AuthRepository].
///
/// Responsibilities:
/// 1. Forward calls to the remote data source.
/// 2. Map every SDK exception to a typed [Failure] via [ErrorMapper].
/// 3. Stream the resolved profile via [authChanges].
class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({required AuthRemoteDataSource remote}) : _remote = remote;

  final AuthRemoteDataSource _remote;
  StreamController<Profile?>? _controller;

  // ============================================================
  // Public API
  // ============================================================

  @override
  Future<Either<Failure, Profile>> signIn(String email, String password) async {
    try {
      final ProfileModel model = await _remote.signIn(
        email: email,
        password: password,
      );
      _emit(model.toEntity());
      return Right<Failure, Profile>(model.toEntity());
    } catch (e, st) {
      AppLogger.error('auth', e, st);
      return Left<Failure, Profile>(ErrorMapper.toFailure(e, st));
    }
  }

  @override
  Future<Either<Failure, Unit>> register(RegisterInput input) async {
    try {
      await _remote.register(
        email: input.email,
        password: input.password,
        userMeta: <String, dynamic>{
          'full_name': input.fullName,
          'school_id': input.schoolId,
          'nip': input.nip,
          'phone': input.phone,
        },
      );
      return const Right<Failure, Unit>(unit);
    } catch (e, st) {
      AppLogger.error('auth', e, st);
      return Left<Failure, Unit>(ErrorMapper.toFailure(e, st));
    }
  }

  @override
  Future<Either<Failure, Unit>> forgotPassword(String email) async {
    try {
      await _remote.forgotPassword(email: email);
      return const Right<Failure, Unit>(unit);
    } catch (e, st) {
      AppLogger.error('auth', e, st);
      final String msg = e.toString();
      // Surface network errors so the user can retry.
      if (msg.contains('SocketException') || msg.contains('Network')) {
        return Left<Failure, Unit>(ErrorMapper.toFailure(e, st));
      }
      // Surface rate-limit errors (429) — the user must wait.
      if (msg.contains('rate_limit') || msg.contains('429')) {
        return Left<Failure, Unit>(
          const AuthFailure(
            'Terlalu banyak percobaan. Silakan tunggu beberapa jam lalu coba lagi.',
          ),
        );
      }
      // Privacy: swallow other errors to prevent email enumeration (PRD §10.4).
      return const Right<Failure, Unit>(unit);
    }
  }

  @override
  Future<Either<Failure, Profile?>> restoreSession() async {
    try {
      final ProfileModel? model = await _remote.restoreSession();
      final Profile? profile = model?.toEntity();
      _emit(profile);
      return Right<Failure, Profile?>(profile);
    } catch (e, st) {
      AppLogger.error('auth', e, st);
      return Left<Failure, Profile?>(ErrorMapper.toFailure(e, st));
    }
  }

  @override
  Future<Either<Failure, Unit>> signOut() async {
    try {
      await _remote.signOut();
      _emit(null);
      return const Right<Failure, Unit>(unit);
    } catch (e, st) {
      AppLogger.error('auth', e, st);
      // Still clear local state — sign-out should never block the UI.
      _emit(null);
      return const Right<Failure, Unit>(unit);
    }
  }

  @override
  Stream<Profile?> authChanges() {
    _controller ??= StreamController<Profile?>.broadcast(
      onListen: _subscribeUpstream,
    );
    return _controller!.stream;
  }

  // ============================================================
  // Helpers
  // ============================================================

  StreamSubscription<dynamic>? _upstream;

  void _subscribeUpstream() {
    if (_upstream != null) return;
    _upstream = _remote.authChanges().listen((dynamic event) async {
      try {
        final ProfileModel? model = await _remote.restoreSession();
        _emit(model?.toEntity());
      } catch (e, st) {
        AppLogger.error('auth.changes', e, st);
      }
    });
  }

  void _emit(Profile? profile) {
    _controller?.add(profile);
  }

  Future<void> dispose() async {
    await _upstream?.cancel();
    _upstream = null;
    await _controller?.close();
    _controller = null;
  }
}
