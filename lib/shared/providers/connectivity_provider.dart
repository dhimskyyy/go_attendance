import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/connectivity_service.dart';

/// Snapshot of the latest connectivity result.
final StreamProvider<bool> connectivityProvider = StreamProvider<bool>(
  (Ref ref) {
    final ConnectivityService svc = ref.watch(connectivityServiceProvider);
    return svc.onChange();
  },
);
