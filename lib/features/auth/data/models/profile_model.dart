import '../../../../core/constants/enums.dart';
import '../../domain/entities/profile.dart';

/// Wire-format mirror of `public.profiles` (snake_case columns).
///
/// Keeps JSON / Supabase types out of the domain layer; `toEntity()` produces
/// the framework-free entity used by use cases and providers.
class ProfileModel {
  const ProfileModel({
    required this.id,
    required this.schoolId,
    required this.role,
    required this.fullName,
    required this.email,
    this.nip,
    this.phone,
    this.position,
    this.avatarUrl,
    this.isActive = true,
  });

  final String id;
  final String schoolId;
  final String role;
  final String fullName;
  final String email;
  final String? nip;
  final String? phone;
  final String? position;
  final String? avatarUrl;
  final bool isActive;

  factory ProfileModel.fromJson(Map<String, dynamic> json) {
    return ProfileModel(
      id: json['id'] as String,
      schoolId: json['school_id'] as String,
      role: (json['role'] as String?) ?? 'teacher',
      fullName: (json['full_name'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      nip: json['nip'] as String?,
      phone: json['phone'] as String?,
      position: json['position'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      isActive: (json['is_active'] as bool?) ?? true,
    );
  }

  Map<String, dynamic> toInsertJson() => <String, dynamic>{
        'id': id,
        'school_id': schoolId,
        'role': role,
        'full_name': fullName,
        'email': email,
        if (nip != null) 'nip': nip,
        if (phone != null) 'phone': phone,
        if (position != null) 'position': position,
        if (avatarUrl != null) 'avatar_url': avatarUrl,
        'is_active': isActive,
      };

  Map<String, dynamic> toUpdateJson() => <String, dynamic>{
        if (fullName.isNotEmpty) 'full_name': fullName,
        if (phone != null) 'phone': phone,
        if (position != null) 'position': position,
        if (avatarUrl != null) 'avatar_url': avatarUrl,
      };

  Profile toEntity() => Profile(
        id: id,
        schoolId: schoolId,
        role: UserRole.fromWire(role),
        fullName: fullName,
        email: email,
        nip: nip,
        phone: phone,
        position: position,
        avatarUrl: avatarUrl,
        isActive: isActive,
      );

  factory ProfileModel.fromEntity(Profile p) => ProfileModel(
        id: p.id,
        schoolId: p.schoolId,
        role: p.role.wire,
        fullName: p.fullName,
        email: p.email,
        nip: p.nip,
        phone: p.phone,
        position: p.position,
        avatarUrl: p.avatarUrl,
        isActive: p.isActive,
      );
}
