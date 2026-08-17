import '../../domain/entities/admin_teacher.dart';

class AdminTeacherModel {
  const AdminTeacherModel({
    required this.id,
    required this.fullName,
    required this.nip,
    required this.position,
    required this.avatarUrl,
    required this.presentCount,
    required this.lateCount,
    required this.autoCheckoutCount,
  });

  final String id;
  final String fullName;
  final String? nip;
  final String? position;
  final String? avatarUrl;
  final int presentCount;
  final int lateCount;
  final int autoCheckoutCount;

  factory AdminTeacherModel.fromJson(Map<String, dynamic> json) {
    return AdminTeacherModel(
      id: json['id'] as String,
      fullName: json['full_name'] as String? ?? 'Unknown',
      nip: json['nip'] as String?,
      position: json['position'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      presentCount: (json['present_count'] as int?) ?? 0,
      lateCount: (json['late_count'] as int?) ?? 0,
      autoCheckoutCount: (json['auto_checkout_count'] as int?) ?? 0,
    );
  }

  AdminTeacher toEntity() => AdminTeacher(
    id: id,
    fullName: fullName,
    nip: nip,
    position: position,
    avatarUrl: avatarUrl,
    presentCount: presentCount,
    lateCount: lateCount,
    autoCheckoutCount: autoCheckoutCount,
  );
}
