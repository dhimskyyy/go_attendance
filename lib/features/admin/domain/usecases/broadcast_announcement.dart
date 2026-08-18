import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../repositories/admin_repository.dart';

class BroadcastAnnouncement {
  BroadcastAnnouncement(this._repository);

  final AdminRepository _repository;

  /// Broadcasts a [title]/[body] announcement to all teachers in the admin's
  /// school via the `broadcast-announcement` Edge Function (TDD §11.7).
  /// Returns the number of recipients that received the notification.
  Future<Either<Failure, int>> call({
    required String title,
    required String body,
  }) {
    return _repository.broadcastAnnouncement(title: title, body: body);
  }
}