import 'package:flutter/material.dart';

import '../../domain/repositories/home_repository.dart';

class MonthlySummaryChips extends StatelessWidget {
  const MonthlySummaryChips({required this.summary, super.key});

  final MonthlySummary summary;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        _chip(context, 'Present', summary.present, Icons.check_circle_outline),
        _chip(context, 'Late', summary.late, Icons.access_time),
        _chip(context, 'Checked out', summary.checkedOut, Icons.logout),
        _chip(context, 'Auto', summary.autoCheckout, Icons.bedtime_outlined),
      ],
    );
  }

  Widget _chip(BuildContext context, String label, int value, IconData icon) {
    return Chip(
      avatar: Icon(icon, size: 18),
      label: Text('$label: $value'),
      side: BorderSide(color: Theme.of(context).colorScheme.outline),
      backgroundColor: Theme.of(context).colorScheme.surface,
    );
  }
}
