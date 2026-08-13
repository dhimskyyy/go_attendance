import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/routes.dart';
import '../../../../shared/widgets/empty_state.dart';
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
              _InfoCard(label: 'Sekolah', value: 'ID: ${profileData.schoolId}'),
              _InfoCard(label: 'Posisi', value: profileData.position ?? '-'),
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
            CircleAvatar(
              radius: 60,
              backgroundImage: NetworkImage(profileData.avatarUrl!),
            )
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
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Batal'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Ya'),
                    ),
                  ],
                ),
              );
              if (confirm == true && context.mounted) {
                await ref.read(logoutUseCaseProvider)();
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
