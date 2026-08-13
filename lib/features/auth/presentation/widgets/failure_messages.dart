import 'package:flutter/material.dart';

import '../../../../core/error/failures.dart';

/// Maps a [Failure] into a user-friendly message + recovery hint.
///
/// Keeps failure→UI translation out of individual screens (TDD §14.5).
class FailureMessages {
  const FailureMessages._();

  static String toMessage(Failure failure) {
    if (failure is ValidationFailure) {
      return failure.message; // already user-friendly
    }
    if (failure is NetworkFailure) {
      return 'You are offline. Please check your connection.';
    }
    if (failure is AuthFailure) {
      return failure.message;
    }
    if (failure is ServerFailure) {
      return 'A server error occurred. Please try again.';
    }
    if (failure is PermissionFailure) {
      return 'Permission denied. Please enable it in Settings.';
    }
    if (failure is LocationFailure) {
      return 'Location is unavailable. Please enable GPS.';
    }
    if (failure is FaceFailure) {
      return failure.message;
    }
    if (failure is StorageFailure) {
      return 'Upload failed. Please try again.';
    }
    if (failure is CacheFailure) {
      return 'Local cache error.';
    }
    return failure.message.isNotEmpty
        ? failure.message
        : 'Something went wrong.';
  }
}

/// Convenience to show a SnackBar from a [Failure].
void showFailureSnackBar(BuildContext context, Failure failure) {
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(FailureMessages.toMessage(failure)),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
