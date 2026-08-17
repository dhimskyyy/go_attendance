import '../../domain/entities/recap_item.dart';

class RecapItemModel {
  const RecapItemModel({
    required this.teacherId,
    required this.teacherName,
    required this.teacherNip,
    required this.present,
    required this.late,
    required this.autoCheckout,
    required this.absent,
  });

  final String teacherId;
  final String teacherName;
  final String? teacherNip;
  final int present;
  final int late;
  final int autoCheckout;
  final int absent;

  int get total => present + late + autoCheckout + absent;

  factory RecapItemModel.fromJson(Map<String, dynamic> json) {
    return RecapItemModel(
      teacherId: json['teacher_id'] as String,
      teacherName: json['teacher_name'] as String? ?? 'Unknown',
      teacherNip: json['teacher_nip'] as String?,
      present: (json['present_count'] as int?) ?? 0,
      late: (json['late_count'] as int?) ?? 0,
      autoCheckout: (json['auto_checkout_count'] as int?) ?? 0,
      absent: (json['absent_count'] as int?) ?? 0,
    );
  }

  RecapItem toEntity() => RecapItem(
    teacherId: teacherId,
    teacherName: teacherName,
    teacherNip: teacherNip,
    present: present,
    late: late,
    autoCheckout: autoCheckout,
    absent: absent,
    total: total,
  );
}
