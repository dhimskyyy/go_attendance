import 'package:flutter/material.dart';

import '../../core/theme/spacing.dart';

/// Reusable primary button with enabled / disabled / loading / success states.
///
/// The [helper] string explains why a button is disabled (PRD §10.15).
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.success = false,
    this.helper,
    this.icon,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final bool success;
  final String? helper;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null && !loading && !success;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: enabled ? onPressed : null,
            child: loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : success
                    ? const Icon(Icons.check_circle_outline)
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (icon != null) ...<Widget>[
                            Icon(icon, size: 18),
                            const SizedBox(width: AppSpacing.xs),
                          ],
                          Text(label),
                        ],
                      ),
          ),
        ),
        if (helper != null) ...<Widget>[
          const SizedBox(height: AppSpacing.xxs),
          Text(
            helper!,
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}
