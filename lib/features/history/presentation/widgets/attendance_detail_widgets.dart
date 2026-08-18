import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/enums.dart';
import '../../../admin/presentation/providers/admin_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../providers/history_providers.dart';

/// Displays a private attendance photo by resolving the stored storage path
/// into a short-lived signed URL before rendering (bucket is private, so the
/// raw path cannot be loaded directly by [Image.network]).
///
/// Teachers resolve their own photos via owner storage RLS; admins resolve
/// photos through the `sign-photo-url` Edge Function, which enforces
/// same-school access (TDD §8.6).
class PhotoViewer extends ConsumerWidget {
  const PhotoViewer({required this.photoPath, super.key});

  final String photoPath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileSelectorProvider);
    final bool isAdmin = profile?.role == UserRole.admin;
    final signedAsync = isAdmin
        ? ref.watch(adminSignedPhotoUrlProvider(photoPath))
        : ref.watch(signedPhotoUrlProvider(photoPath));

    return signedAsync.when(
      loading: () => Container(
        height: 300,
        color: Colors.grey[200],
        child: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Container(
        height: 300,
        color: Colors.grey[300],
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.broken_image, size: 48),
              SizedBox(height: 8),
              Text('Foto tidak dapat dimuat.'),
            ],
          ),
        ),
      ),
      data: (signedUrl) => ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          signedUrl,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              height: 300,
              color: Colors.grey[300],
              child: const Center(child: Icon(Icons.broken_image, size: 48)),
            );
          },
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return Container(
              height: 300,
              color: Colors.grey[200],
              child: const Center(child: CircularProgressIndicator()),
            );
          },
        ),
      ),
    );
  }
}

class InfoRow extends StatelessWidget {
  const InfoRow({required this.label, required this.value, super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
