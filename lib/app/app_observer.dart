import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/logger.dart';

/// Observes Riverpod providers for diagnostic logging.
///
/// Verbose by design — agents can leave it on or filter by provider name.
class AppProviderObserver extends ProviderObserver {
  @override
  void didUpdateProvider(
    ProviderBase<Object?> provider,
    Object? previousValue,
    Object? newValue,
    ProviderContainer container,
  ) {
    final providerName = provider.name ?? provider.runtimeType.toString();

    if (providerName.contains('StreamProvider<DateTime>')) {
      return;
    }

    AppLogger.debug(
      'provider',
      '$providerName '
          '${previousValue.toString().substring(0, previousValue.toString().length.clamp(0, 64))} '
          '-> ${newValue.toString().substring(0, newValue.toString().length.clamp(0, 64))}',
    );
  }

  @override
  void providerDidFail(
    ProviderBase<Object?> provider,
    Object error,
    StackTrace stackTrace,
    ProviderContainer container,
  ) {
    AppLogger.error('provider', error, stackTrace);
  }
}
