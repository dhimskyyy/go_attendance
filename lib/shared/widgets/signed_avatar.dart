import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_constants.dart';
import '../../services/storage_service.dart';

/// Avatar that resolves a relative storage path (e.g. `<userId>/avatar.jpg`)
/// into a signed URL before rendering. Falls back to a person icon on
/// missing path, loading, or signing errors — never throws into the image
/// pipeline with a bare storage path.
class SignedAvatar extends ConsumerWidget {
  const SignedAvatar({this.path, this.radius = 24, super.key});

  final String? path;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (path == null || path!.isEmpty) {
      return CircleAvatar(
        radius: radius,
        child: Icon(Icons.person, size: radius),
      );
    }

    final storage = ref.watch(storageServiceProvider);
    return FutureBuilder<String>(
      future: storage.signedUrl(
        bucket: SupabaseConfig.avatarsBucket,
        path: path!,
      ),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return CircleAvatar(
            radius: radius,
            backgroundImage: NetworkImage(snapshot.data!),
          );
        }
        if (snapshot.hasError) {
          return CircleAvatar(
            radius: radius,
            child: Icon(Icons.person, size: radius),
          );
        }
        return CircleAvatar(
          radius: radius,
          child: SizedBox(
            width: radius,
            height: radius,
            child: const CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      },
    );
  }
}