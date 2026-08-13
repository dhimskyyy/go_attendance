import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Stream of connectivity changes plus a current snapshot.
abstract interface class ConnectivityService {
  Stream<bool> onChange();
  Future<bool> isOnline();
}

class ConnectivityPlusService implements ConnectivityService {
  ConnectivityPlusService([Connectivity? connectivity])
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;
  StreamSubscription<List<ConnectivityResult>>? _sub;
  final StreamController<bool> _controller = StreamController<bool>.broadcast();

  @override
  Stream<bool> onChange() {
    _sub ??= _connectivity.onConnectivityChanged.listen((results) {
      _controller.add(_isOnlineResults(results));
    });
    return _controller.stream;
  }

  @override
  Future<bool> isOnline() async {
    final List<ConnectivityResult> results = await _connectivity
        .checkConnectivity();
    return _isOnlineResults(results);
  }

  bool _isOnlineResults(List<ConnectivityResult> results) {
    return results.any(
      (ConnectivityResult r) =>
          r != ConnectivityResult.none &&
          r != ConnectivityResult.bluetooth &&
          r != ConnectivityResult.other,
    );
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    await _controller.close();
  }
}

/// DI seam — overridden in tests with fakes.
final Provider<ConnectivityService> connectivityServiceProvider =
    Provider<ConnectivityService>((Ref ref) {
      final service = ConnectivityPlusService();
      ref.onDispose(service.dispose);
      return service;
    });
