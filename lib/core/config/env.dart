import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Build-time environment configuration, sourced from `--dart-define`.
///
/// Never hardcode secrets in source. The only writable values for developers
/// and CI are:
///   * `SUPABASE_URL`         — the project's REST URL
///   * `SUPABASE_ANON_KEY`    — the publishable anon key
///   * `GOOGLE_MAPS_API_KEY`  — for the geofence mini-map (M2+)
///
/// Example local invocation:
/// ```
/// flutter run \
///   --dart-define=SUPABASE_URL=https://<id>.supabase.co \
///   --dart-define=SUPABASE_ANON_KEY=eyJhbGc... \
///   --dart-define=GOOGLE_MAPS_API_KEY=AIza...
/// ```
@immutable
class Env {
  const Env({
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    required this.googleMapsApiKey,
    required this.environment,
  });

  factory Env.fromDartDefine() {
    const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
    const String supabaseAnonKey =
        String.fromEnvironment('SUPABASE_ANON_KEY');
    const String googleMapsApiKey =
        String.fromEnvironment('GOOGLE_MAPS_API_KEY');
    const String environment = String.fromEnvironment(
      'ENVIRONMENT',
      defaultValue: 'development',
    );

    return const Env(
      supabaseUrl: supabaseUrl,
      supabaseAnonKey: supabaseAnonKey,
      googleMapsApiKey: googleMapsApiKey,
      environment: environment,
    );
  }

  final String supabaseUrl;
  final String supabaseAnonKey;
  final String googleMapsApiKey;
  final String environment;

  bool get isProduction => environment == 'production';
  bool get hasSupabaseConfig =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Env &&
          other.supabaseUrl == supabaseUrl &&
          other.supabaseAnonKey == supabaseAnonKey &&
          other.googleMapsApiKey == googleMapsApiKey &&
          other.environment == environment;

  @override
  int get hashCode => Object.hash(
        supabaseUrl,
        supabaseAnonKey,
        googleMapsApiKey,
        environment,
      );
}

/// Overridden in `bootstrap()` with the value read from `--dart-define`.
/// Throwing by default ensures the app cannot silently start without an
/// explicit environment.
final Provider<Env> envProvider = Provider<Env>(
  (Ref ref) => throw StateError(
    'envProvider must be overridden in bootstrap() before any widget reads it.',
  ),
);
