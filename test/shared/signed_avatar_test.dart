import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/theme/app_theme.dart';
import 'package:go_attendance/services/storage_service.dart';
import 'package:go_attendance/shared/widgets/signed_avatar.dart';

class _FakeStorage implements StorageService {
  _FakeStorage({this.url, this.error});

  final String? url;
  final Object? error;

  @override
  Future<String> uploadAttendancePhoto({
    required String teacherId,
    required DateTime attendanceDate,
    required String kind,
    required Uint8List bytes,
  }) async =>
      'unused';

  @override
  Future<String> uploadAvatar({
    required String userId,
    required Uint8List bytes,
  }) async =>
      'unused';

  @override
  Future<String> signedUrl({required String bucket, required String path}) async {
    if (error != null) throw error!;
    return url ?? 'https://example.com/$path';
  }
}

Widget _wrap({StorageService? storage, String? path}) {
  return ProviderScope(
    overrides: [storageServiceProvider.overrideWithValue(storage ?? _FakeStorage())],
    child: MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: SignedAvatar(path: path)),
    ),
  );
}

void main() {
  testWidgets('renders person icon when path is null', (tester) async {
    await tester.pumpWidget(_wrap(path: null));
    expect(find.byIcon(Icons.person), findsOneWidget);
  });

  testWidgets('renders person icon when path is empty', (tester) async {
    await tester.pumpWidget(_wrap(path: ''));
    expect(find.byIcon(Icons.person), findsOneWidget);
  });

  testWidgets('renders loading then resolves to signed network image', (tester) async {
    await tester.pumpWidget(
      _wrap(path: 'u1/avatar.jpg', storage: _FakeStorage(url: 'https://cdn.test/avatar.png')),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump();

    final CircleAvatar avatar =
        tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    final NetworkImage image = avatar.backgroundImage! as NetworkImage;
    expect(image.url, 'https://cdn.test/avatar.png');
  });

  testWidgets('falls back to person icon on signing error', (tester) async {
    await tester.pumpWidget(
      _wrap(path: 'u1/avatar.jpg', storage: _FakeStorage(error: Exception('sign failed'))),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.person), findsOneWidget);
  });
}