import 'package:flutter/foundation.dart';

import '../../../../core/constants/enums.dart';
import '../../domain/entities/notification_item.dart';

@immutable
class NotificationModel {
  const NotificationModel({
    required this.id,
    required this.userId,
    required this.type,
    required this.title,
    required this.body,
    required this.isRead,
    required this.createdAt,
    required this.attendanceId,
  });

  final String id;
  final String userId;
  final NotificationType type;
  final String title;
  final String body;
  final bool isRead;
  final DateTime createdAt;
  final String? attendanceId;

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      type: NotificationType.fromWire(
        (json['type'] as String?) ?? 'system_announcement',
      ),
      title: (json['title'] as String?) ?? '',
      body: (json['body'] as String?) ?? '',
      isRead: (json['is_read'] as bool?) ?? false,
      createdAt: DateTime.parse(json['created_at'] as String),
      attendanceId: json['attendance_id'] as String?,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'user_id': userId,
    'type': type.wire,
    'title': title,
    'body': body,
    'is_read': isRead,
    'created_at': createdAt.toIso8601String(),
    if (attendanceId != null) 'attendance_id': attendanceId,
  };

  NotificationItem toEntity() => NotificationItem(
    id: id,
    userId: userId,
    type: type,
    title: title,
    body: body,
    isRead: isRead,
    createdAt: createdAt,
    attendanceId: attendanceId,
  );

  factory NotificationModel.fromEntity(NotificationItem entity) =>
      NotificationModel(
        id: entity.id,
        userId: entity.userId,
        type: entity.type,
        title: entity.title,
        body: entity.body,
        isRead: entity.isRead,
        createdAt: entity.createdAt,
        attendanceId: entity.attendanceId,
      );
}
