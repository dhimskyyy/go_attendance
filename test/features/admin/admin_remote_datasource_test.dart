import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/features/admin/data/datasources/admin_remote_datasource.dart';
import 'package:go_attendance/services/supabase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('AdminRemoteDataSource edge functions', () {
    test('broadcastAnnouncement returns sent count', () async {
      final supabase = _FakeSupabaseService(
        onInvoke: (name, body) => const FunctionResponse(
          status: 200,
          data: <String, dynamic>{'sent': 5},
        ),
      );
      final ds = AdminRemoteDataSource(supabase: supabase);

      final int sent = await ds.broadcastAnnouncement(
        title: 'Rapat',
        body: 'Besar',
      );

      expect(sent, 5);
      expect(supabase.lastFunction, 'broadcast-announcement');
      expect(supabase.lastBody, <String, String>{'title': 'Rapat', 'body': 'Besar'});
    });

    test('broadcastAnnouncement throws on error body', () async {
      final supabase = _FakeSupabaseService(
        onInvoke: (name, body) => const FunctionResponse(
          status: 200,
          data: <String, dynamic>{'error': 'Admin role required'},
        ),
      );
      final ds = AdminRemoteDataSource(supabase: supabase);

      expect(
        () => ds.broadcastAnnouncement(title: 'Rapat', body: 'Besar'),
        throwsA(isA<FunctionsHttpException>()),
      );
    });

    test('broadcastAnnouncement throws on non-2xx', () async {
      final supabase = _FakeSupabaseService(
        onInvoke: (name, body) => const FunctionResponse(
          status: 401,
          data: <String, dynamic>{'error': 'Missing bearer token'},
        ),
      );
      final ds = AdminRemoteDataSource(supabase: supabase);

      expect(
        () => ds.broadcastAnnouncement(title: 'Rapat', body: 'Besar'),
        throwsA(isA<FunctionsHttpException>()),
      );
    });

    test('getSignedPhotoUrl returns signed url', () async {
      final supabase = _FakeSupabaseService(
        onInvoke: (name, body) => const FunctionResponse(
          status: 200,
          data: <String, dynamic>{'signedUrl': 'https://edge.example/p.jpg'},
        ),
      );
      final ds = AdminRemoteDataSource(supabase: supabase);

      final String url = await ds.getSignedPhotoUrl(
        photoPath: 'u1/2026-08-18/checkin.jpg',
      );

      expect(url, 'https://edge.example/p.jpg');
      expect(supabase.lastFunction, 'sign-photo-url');
      expect(
        supabase.lastBody,
        <String, String>{'path': 'u1/2026-08-18/checkin.jpg'},
      );
    });

    test('getSignedPhotoUrl throws when signed url missing', () async {
      final supabase = _FakeSupabaseService(
        onInvoke: (name, body) => const FunctionResponse(
          status: 404,
          data: <String, dynamic>{'error': 'Photo not found'},
        ),
      );
      final ds = AdminRemoteDataSource(supabase: supabase);

      expect(
        () => ds.getSignedPhotoUrl(photoPath: 'u1/2026-08-18/checkin.jpg'),
        throwsA(isA<FunctionsHttpException>()),
      );
    });
  });
}

class _FakeSupabaseService extends SupabaseService {
  _FakeSupabaseService({required this.onInvoke})
    : super(client: SupabaseClient('https://fake.supabase.co', 'anon-key'));

  final FunctionResponse Function(String name, Object? body) onInvoke;
  String? lastFunction;
  Object? lastBody;

  @override
  Future<FunctionResponse> invokeEdgeFunction(
    String functionName, {
    Map<String, String>? headers,
    Object? body,
  }) {
    lastFunction = functionName;
    lastBody = body;
    return Future.value(onInvoke(functionName, body));
  }
}