import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/config/app_constants.dart';

/// Secure storage for sensitive tokens (iOS Keychain on iOS, EncryptedSharedPreferences
/// on Android). Never store refresh tokens in plain `SharedPreferences`.
abstract interface class SecureStorageService {
  Future<void> writeToken({
    required String accessToken,
    required String refreshToken,
  });

  Future<({String access, String refresh})?> readTokens();

  Future<void> clear();
}

class FlutterSecureStorageService implements SecureStorageService {
  FlutterSecureStorageService([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock,
              ),
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;

  @override
  Future<void> writeToken({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(
      key: AppConstants.secureAccessTokenKey,
      value: accessToken,
    );
    await _storage.write(
      key: AppConstants.secureRefreshTokenKey,
      value: refreshToken,
    );
  }

  @override
  Future<({String access, String refresh})?> readTokens() async {
    final String? access = await _storage.read(
      key: AppConstants.secureAccessTokenKey,
    );
    final String? refresh = await _storage.read(
      key: AppConstants.secureRefreshTokenKey,
    );
    if (access == null || refresh == null) return null;
    return (access: access, refresh: refresh);
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: AppConstants.secureAccessTokenKey);
    await _storage.delete(key: AppConstants.secureRefreshTokenKey);
  }
}

final Provider<SecureStorageService> secureStorageServiceProvider =
    Provider<SecureStorageService>(
  (Ref ref) => FlutterSecureStorageService(),
);
