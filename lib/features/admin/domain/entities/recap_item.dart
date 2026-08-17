class RecapItem {
  const RecapItem({
    required this.teacherId,
    required this.teacherName,
    required this.teacherNip,
    required this.present,
    required this.late,
    required this.autoCheckout,
    required this.absent,
    required this.total,
  });

  final String teacherId;
  final String teacherName;
  final String? teacherNip;
  final int present;
  final int late;
  final int autoCheckout;
  final int absent;
  final int total;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RecapItem &&
          runtimeType == other.runtimeType &&
          teacherId == other.teacherId;

  @override
  int get hashCode => teacherId.hashCode;
}
