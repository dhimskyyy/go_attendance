import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Thin facade over [Supabase] so we don't sprinkle `Supabase.instance.client`
/// throughout the codebase.
///
/// Per TDD §2.7, SDKs only cross the infrastructure seam via narrow wrappers
/// in `lib/services/`. DataSources call these methods; nothing else does.
class SupabaseService {
  SupabaseService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  SupabaseClient get client => _client;

  GoTrueClient get auth => _client.auth;

  /// Auth user id (or null when signed out).
  String? get currentUserId => _client.auth.currentUser?.id;

  /// Convenience for RPC calls.
  Future<dynamic> rpc(String functionName, {Map<String, dynamic>? params}) {
    return _client.rpc(functionName, params: params);
  }

  /// Invokes an Edge Function (e.g. `broadcast-announcement`,
  /// `sign-photo-url`, `validate-attendance`). SDK surface stays confined to
  /// this wrapper per TDD §2.7.
  Future<FunctionResponse> invokeEdgeFunction(
    String functionName, {
    Map<String, String>? headers,
    Object? body,
  }) {
    return _client.functions.invoke(
      functionName,
      headers: headers,
      body: body,
    );
  }

  PostgrestQueryBuilder table(String name) => _client.from(name);

  SupabaseStorageClient get storage => _client.storage;

  /// A realtime channel for the given topic.
  RealtimeChannel channel(String topic) => _client.channel(topic);
}

/// DI seam — overridden in tests with fakes.
final Provider<SupabaseService> supabaseServiceProvider =
    Provider<SupabaseService>((Ref ref) => SupabaseService());
