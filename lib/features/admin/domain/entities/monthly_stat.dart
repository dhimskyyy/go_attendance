class MonthlyStat {
  const MonthlyStat({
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

  int get total => present + late + autoCheckout + absent;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MonthlyStat &&
          runtimeType == other.runtimeType &&
          month == other.month;

  @override
  int get hashCode => month.hashCode;
}
