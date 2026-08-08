import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../error/failures.dart';

/// Ergonomic extensions on `AsyncValue` so screens can render the four
/// required states uniformly.
extension AsyncValueX<T> on AsyncValue<T> {
  /// Whether the value represents an error caused by a [ValidationFailure].
  bool get isValidationError {
    final Object? err = error;
    return err is ValidationFailure;
  }

  /// Whether the error suggests the user retry.
  bool get isRetryable {
    final Object? err = error;
    if (err is NetworkFailure || err is ServerFailure) return true;
    return false;
  }
}

extension AsyncValueWidgetX<T> on AsyncValue<T> {
  /// Render [loading] / [error] / [data] explicitly. Empty state is conveyed
  /// through [data] returning null/empty list — the caller decides.
  Widget whenView({
    required Widget Function() loading,
    required Widget Function(Object error, StackTrace? stack) error,
    required Widget Function(T data) data,
  }) {
    return when(
      loading: loading,
      error: (Object e, StackTrace s) => error(e, s),
      data: data,
    );
  }
}

/// Shorthand for `ref.watch(provider).requireValue` with the value or null.
extension RefX on Ref {
  T requireValueOrNull<T>(ProviderListenable<AsyncValue<T>> provider) {
    final AsyncValue<T> v = watch(provider);
    return v.maybeWhen<T>(data: (T d) => d, orElse: () => null as T);
  }
}
