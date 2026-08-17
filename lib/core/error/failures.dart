import 'package:flutter/foundation.dart';

/// Sealed failure hierarchy crossing the data → presentation boundary.
///
/// Repositories return these instead of throwing; the UI maps each to a
/// specific recovery affordance (retry, open settings, …).
///
/// Adding a new failure means:
///   1. Add the new subclass here.
///   2. Map it in `error_mapper.dart`.
///   3. Render it in `extensions/async_value_ext.dart` for AsyncValue.error.
@immutable
sealed class Failure {
  const Failure(this.message);
  final String message;

  @override
  String toString() => message;
}

class NetworkFailure extends Failure {
  const NetworkFailure(super.message);
}

class AuthFailure extends Failure {
  const AuthFailure(super.message);
}

class PermissionFailure extends Failure {
  const PermissionFailure(super.message);
}

class LocationFailure extends Failure {
  const LocationFailure(super.message);
}

class FaceFailure extends Failure {
  const FaceFailure(super.message);
}

class ServerFailure extends Failure {
  const ServerFailure(super.message);
}

class CacheFailure extends Failure {
  const CacheFailure(super.message);
}

class StorageFailure extends Failure {
  const StorageFailure(super.message);
}

class UnknownFailure extends Failure {
  const UnknownFailure(super.message);
}

/// Business-rule violation surfaced as a typed [reason] for targeted UI.
///
/// The [reason] drives the user copy and (optionally) the recovery action.
enum ValidationReason {
  tooEarly,
  tooLate,
  duplicate,
  noCheckIn,
  holiday,
  outOfRange,
  mockLocation,
  weakPassword,
  emailInUse,
  invalidCredentials,
}

@immutable
class ValidationFailure extends Failure {
  const ValidationFailure(super.message, this.reason);
  final ValidationReason reason;
}
