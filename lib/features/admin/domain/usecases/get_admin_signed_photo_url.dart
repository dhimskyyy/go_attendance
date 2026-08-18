import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../repositories/admin_repository.dart';

class GetAdminSignedPhotoUrl {
  GetAdminSignedPhotoUrl(this._repository);

  final AdminRepository _repository;

  /// Resolves a private attendance photo storage path into a signed URL via
  /// the `sign-photo-url` Edge Function, which enforces same-school admin
  /// access (TDD §8.6).
  Future<Either<Failure, String>> call({required String photoPath}) {
    return _repository.getSignedPhotoUrl(photoPath: photoPath);
  }
}