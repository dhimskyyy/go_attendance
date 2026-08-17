import '../../../../core/constants/enums.dart';
import '../../domain/entities/attendance_history_item.dart';

class AttendanceHistoryModel {
  const AttendanceHistoryModel({
    required this.id,
    required this.date,
    required this.checkInAt,
    required this.checkOutAt,
    required this.status,
    required this.isLate,
    required this.distanceM,
    required this.workingDurationMin,
    required this.checkInPhotoUrl,
    required this.checkOutPhotoUrl,
    required this.processingStatus,
  });

  final String id;
  final DateTime date;
  final DateTime? checkInAt;
  final DateTime? checkOutAt;
  final AttendanceStatus status;
  final bool isLate;
  final int? distanceM;
  final int? workingDurationMin;
  final String? checkInPhotoUrl;
  final String? checkOutPhotoUrl;
  final ProcessingStatus processingStatus;

  factory AttendanceHistoryModel.fromJson(Map<String, dynamic> json) {
    return AttendanceHistoryModel(
      id: json['id'] as String,
      date: DateTime.parse(json['attendance_date'] as String),
      checkInAt: json['check_in_at'] == null
          ? null
          : DateTime.parse(json['check_in_at'] as String),
      checkOutAt: json['check_out_at'] == null
          ? null
          : DateTime.parse(json['check_out_at'] as String),
      status: AttendanceStatus.fromWire(
        (json['status'] as String?) ?? 'present',
      ),
      isLate: (json['is_late'] as bool?) ?? false,
      distanceM: _asInt(json['distance_m']),
      workingDurationMin: _asInt(json['working_duration_min']),
      checkInPhotoUrl: json['check_in_photo_url'] as String?,
      checkOutPhotoUrl: json['check_out_photo_url'] as String?,
      processingStatus: ProcessingStatus.fromWire(
        (json['processing_status'] as String?) ?? 'valid',
      ),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'attendance_date': _formatDate(date),
    if (checkInAt != null) 'check_in_at': checkInAt!.toIso8601String(),
    if (checkOutAt != null) 'check_out_at': checkOutAt!.toIso8601String(),
    'status': status.wire,
    'is_late': isLate,
    if (distanceM != null) 'distance_m': distanceM,
    if (workingDurationMin != null) 'working_duration_min': workingDurationMin,
    if (checkInPhotoUrl != null) 'check_in_photo_url': checkInPhotoUrl,
    if (checkOutPhotoUrl != null) 'check_out_photo_url': checkOutPhotoUrl,
    'processing_status': processingStatus.wire,
  };

  AttendanceHistoryItem toEntity() => AttendanceHistoryItem(
    id: id,
    date: date,
    checkInAt: checkInAt,
    checkOutAt: checkOutAt,
    status: status,
    isLate: isLate,
    distanceM: distanceM,
    workingDurationMin: workingDurationMin,
    checkInPhotoUrl: checkInPhotoUrl,
    checkOutPhotoUrl: checkOutPhotoUrl,
    processingStatus: processingStatus,
  );

  factory AttendanceHistoryModel.fromEntity(AttendanceHistoryItem entity) =>
      AttendanceHistoryModel(
        id: entity.id,
        date: entity.date,
        checkInAt: entity.checkInAt,
        checkOutAt: entity.checkOutAt,
        status: entity.status,
        isLate: entity.isLate,
        distanceM: entity.distanceM,
        workingDurationMin: entity.workingDurationMin,
        checkInPhotoUrl: entity.checkInPhotoUrl,
        checkOutPhotoUrl: entity.checkOutPhotoUrl,
        processingStatus: entity.processingStatus,
      );

  static String _formatDate(DateTime d) {
    final String y = d.year.toString().padLeft(4, '0');
    final String m = d.month.toString().padLeft(2, '0');
    final String day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  static int? _asInt(Object? value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }
}
