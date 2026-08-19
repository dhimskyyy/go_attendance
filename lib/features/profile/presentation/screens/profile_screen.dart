import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_constants.dart';
import '../../../../core/constants/enums.dart';
import '../../../../core/routing/routes.dart';
import '../../../../services/storage_service.dart';
import '../../../../shared/widgets/error_retry.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/providers/profile_data_providers.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(profileFutureProvider);
    final profile = ref.watch(currentProfileSelectorProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: profileAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => ErrorRetry(
          message: 'Gagal memuat profil',
          onRetry: () async {
            ref.invalidate(profileFutureProvider);
          },
        ),
        data: (profileData) => SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _AvatarSection(profileData: profileData),
              const SizedBox(height: 24),
              _InfoCard(label: 'Nama Lengkap', value: profileData.fullName),
              _InfoCard(label: 'NIP', value: profileData.nip ?? '-'),
              _InfoCard(label: 'Telepon', value: profileData.phone ?? '-'),
              _InfoCard(label: 'Email', value: profileData.email),
              _SchoolInfoCard(schoolId: profileData.schoolId),
              _InfoCard(label: 'Posisi', value: profileData.role == UserRole.admin ? 'Admin' : (profileData.position ?? 'Guru')),
              const SizedBox(height: 24),
              _ActionButtons(profile: profile),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvatarSection extends StatelessWidget {
  const _AvatarSection({required this.profileData});

  final dynamic profileData;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          if (profileData.avatarUrl != null)
            _SignedAvatar(path: profileData.avatarUrl!)
          else
            CircleAvatar(
              radius: 60,
              child: Icon(
                Icons.person,
                size: 60,
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
          const SizedBox(height: 12),
          Text(
            profileData.fullName,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ],
      ),
    );
  }
}

class _SignedAvatar extends ConsumerWidget {
  const _SignedAvatar({required this.path});

  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storage = ref.watch(storageServiceProvider);
    return FutureBuilder<String>(
      future: storage.signedUrl(
        bucket: SupabaseConfig.avatarsBucket,
        path: path,
      ),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return CircleAvatar(
            radius: 60,
            backgroundImage: NetworkImage(snapshot.data!),
          );
        }
        if (snapshot.hasError) {
          return CircleAvatar(
            radius: 60,
            child: Icon(
              Icons.person,
              size: 60,
              color: Theme.of(context).colorScheme.outline,
            ),
          );
        }
        return const CircleAvatar(
          radius: 60,
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      },
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.labelSmall),
              const SizedBox(height: 4),
              Text(
                value,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SchoolInfoCard extends ConsumerWidget {
  const _SchoolInfoCard({required this.schoolId});
  final String schoolId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schoolNameAsync = ref.watch(schoolNameProvider(schoolId));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Sekolah', style: Theme.of(context).textTheme.labelSmall),
              const SizedBox(height: 4),
              schoolNameAsync.when(
                loading: () => const SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                error: (_, __) => Text(
                  '-',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                data: (name) => Text(
                  name ?? '-',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionButtons extends ConsumerWidget {
  const _ActionButtons({required this.profile});

  final dynamic profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ElevatedButton.icon(
            onPressed: () => context.push(Routes.profileEdit),
            icon: const Icon(Icons.edit),
            label: const Text('Edit Profil'),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () => context.push(Routes.profilePassword),
            icon: const Icon(Icons.lock),
            label: const Text('Ubah Password'),
          ),
          const SizedBox(height: 12),
          FilledButton.tonal(
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Logout'),
                  content: const Text('Anda yakin ingin logout?'),
                  actions: [
                    TextButton(
                      style: ButtonStyle(minimumSize: WidgetStateProperty.all(const Size(48, 48))),
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Batal'),
                    ),
                    TextButton(
                      style: ButtonStyle(minimumSize: WidgetStateProperty.all(const Size(48, 48))),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Ya'),
                    ),
                  ],
                ),
              );
              if (confirm == true && context.mounted) {
                await ref.read(authControllerProvider.notifier).signOut();
                if (context.mounted) {
                  context.go(Routes.login);
                }
              }
            },
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }
}
