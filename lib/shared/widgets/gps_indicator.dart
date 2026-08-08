import 'package:flutter/material.dart';

import '../../core/theme/colors.dart';

enum GpsState { acquiring, ready, denied, disabled }

class GpsIndicator extends StatelessWidget {
  const GpsIndicator({
    required this.state,
    required this.distanceMeters,
    required this.allowedRadiusM,
    super.key,
  });

  final GpsState state;
  final int? distanceMeters;
  final int allowedRadiusM;

  @override
  Widget build(BuildContext context) {
    final ({Color color, String label, IconData icon}) data = _payload();

    return Row(
      children: <Widget>[
        Icon(data.icon, color: data.color, size: 22),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            data.label,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }

  ({Color color, String label, IconData icon}) _payload() {
    switch (state) {
      case GpsState.acquiring:
        return (
          color: AppColors.statusNeutral,
          label: 'Acquiring location…',
          icon: Icons.gps_not_fixed,
        );
      case GpsState.denied:
        return (
          color: AppColors.statusError,
          label: 'Location permission denied',
          icon: Icons.location_off_outlined,
        );
      case GpsState.disabled:
        return (
          color: AppColors.statusError,
          label: 'Location services disabled',
          icon: Icons.location_disabled_outlined,
        );
      case GpsState.ready:
        if (distanceMeters == null) {
          return (
            color: AppColors.statusNeutral,
            label: 'Calculating distance…',
            icon: Icons.gps_not_fixed,
          );
        }
        if (distanceMeters! <= allowedRadiusM) {
          return (
            color: AppColors.statusValid,
            label: 'In range · ${distanceMeters}m from school',
            icon: Icons.gps_fixed,
          );
        }
        return (
          color: AppColors.statusWarning,
          label: 'Outside radius · ${distanceMeters}m',
          icon: Icons.gps_off,
        );
    }
  }
}
