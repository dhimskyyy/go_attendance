import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/routing/routes.dart';
import '../../../../shared/widgets/error_retry.dart';
import '../../../auth/domain/entities/profile.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../auth/presentation/widgets/failure_messages.dart';

class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Profile?> authState = ref.watch(authControllerProvider);

    ref.listen<AsyncValue<Profile?>>(
      authControllerProvider,
      (_, AsyncValue<Profile?> next) {
        if (!next.isLoading && context.mounted) {
          if (next.hasValue) {
            final Profile? profile = next.value;
            if (profile == null) {
              Future.microtask(() {
                if (context.mounted) context.go(Routes.login);
              });
            } else {
              Future.microtask(() {
                if (context.mounted) {
                  final route =
                      profile.role == UserRole.admin ? Routes.adminHome : Routes.home;
                  context.go(route);
                }
              });
            }
          }
        }
      },
    );

    return Scaffold(
      body: authState.when(
        loading: () => const _SplashLoading(),
        error: (Object error, _) => ErrorRetry(
          message: error is Failure
              ? FailureMessages.toMessage(error)
              : 'Could not restore your session.',
          onRetry: () async => ref.invalidate(authControllerProvider),
        ),
        data: (_) => const _SplashLoading(),
      ),
    );
  }
}

class _SplashLoading extends StatelessWidget {
  const _SplashLoading();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(
            Icons.school_outlined,
            size: 72,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 16),
          Text(
            'Go Attendance',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 24),
          const CircularProgressIndicator(),
        ],
      ),
    );
  }
}
