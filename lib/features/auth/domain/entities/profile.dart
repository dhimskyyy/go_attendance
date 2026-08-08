import 'package:flutter/foundation.dart';

import '../../../../core/constants/enums.dart';

@immutable
class Profile {
  const Profile({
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
  final UserRole role;
  final String fullName;
  final String email;
  final String? nip;
  final String? phone;
  final String? position;
  final String? avatarUrl;
  final bool isActive;

  Profile copyWith({
    String? id,
    String? schoolId,
    UserRole? role,
    String? fullName,
    String? email,
    String? nip,
    String? phone,
    String? position,
    String? avatarUrl,
    bool? isActive,
  }) {
    return Profile(
      id: id ?? this.id,
      schoolId: schoolId ?? this.schoolId,
      role: role ?? this.role,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      nip: nip ?? this.nip,
      phone: phone ?? this.phone,
      position: position ?? this.position,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isActive: isActive ?? this.isActive,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Profile &&
          other.id == id &&
          other.schoolId == schoolId &&
          other.role == role &&
          other.fullName == fullName &&
          other.email == email &&
          other.nip == nip &&
          other.phone == phone &&
          other.position == position &&
          other.avatarUrl == avatarUrl &&
          other.isActive == isActive;

  @override
  int get hashCode => Object.hash(
        id,
        schoolId,
        role,
        fullName,
        email,
        nip,
        phone,
        position,
        avatarUrl,
        isActive,
      );
}
