import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Per-second clock provider. Watches drive the [RealtimeClock] widget.
final StreamProvider<DateTime> clockProvider = StreamProvider<DateTime>(
  (Ref ref) async* {
    yield DateTime.now();
    yield* Stream<DateTime>.periodic(
      const Duration(seconds: 1),
      (_) => DateTime.now(),
    );
  },
);
