import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ticks once per second and rebuilds only itself.
///
/// Wrapping with this widget keeps per-second rebuilds isolated to a leaf
/// so the surrounding card / status widgets are not redrawn every second
/// (TDD §5.10 — Rebuild Minimization).
class RealtimeClock extends ConsumerStatefulWidget {
  const RealtimeClock({
    required this.timezone,
    this.format = 'EEE, dd MMM yyyy • HH:mm:ss',
    super.key,
  });

  final String timezone;
  final String format;

  @override
  ConsumerState<RealtimeClock> createState() => _RealtimeClockState();
}

class _RealtimeClockState extends ConsumerState<RealtimeClock> {
  Timer? _timer;
  DateTime _now = DateTime.now().toUtc();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now().toUtc());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DateTime inTz = _now.toLocal();
    final String formatted = _format(inTz);
    return Text(formatted, style: Theme.of(context).textTheme.titleMedium);
  }

  String _format(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    final List<String> months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final List<String> days = <String>[
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ];
    final String weekday = days[(dt.weekday - 1) % 7];
    return '$weekday, ${two(dt.day)} ${months[dt.month - 1]} ${dt.year} • '
        '${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
  }
}
