import '../../domain/entities/monthly_stat.dart';

class MonthlyStatModel {
  const MonthlyStatModel({
    required this.month,
    required this.present,
    required this.late,
    required this.autoCheckout,
    required this.absent,
  });

  final DateTime month;
  final int present;
  final int late;
  final int autoCheckout;
  final int absent;

  factory MonthlyStatModel.fromJson(Map<String, dynamic> json) {
    return MonthlyStatModel(
      month: DateTime.parse(json['month'] as String),
      present: (json['present_cnt'] as int?) ?? 0,
      late: (json['late_cnt'] as int?) ?? 0,
      autoCheckout: (json['auto_cnt'] as int?) ?? 0,
      absent: (json['absent_cnt'] as int?) ?? 0,
    );
  }

  MonthlyStat toEntity() => MonthlyStat(
    month: month,
    present: present,
    late: late,
    autoCheckout: autoCheckout,
    absent: absent,
  );
}
