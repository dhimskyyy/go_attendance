enum HistoryRangeType {
  daily('daily'),
  weekly('weekly'),
  monthly('monthly'),
  yearly('yearly');

  const HistoryRangeType(this.wire);
  final String wire;
}

class HistoryRange {
  const HistoryRange({required this.type, required this.date});

  final HistoryRangeType type;
  final DateTime date;

  (DateTime, DateTime) get period {
    final year = date.year;
    final month = date.month;
    final day = date.day;

    return switch (type) {
      HistoryRangeType.daily => (
        DateTime(year, month, day),
        DateTime(year, month, day, 23, 59, 59),
      ),
      HistoryRangeType.weekly => (
        DateTime(year, month, day).subtract(Duration(days: date.weekday - 1)),
        DateTime(year, month, day)
            .add(Duration(days: 7 - date.weekday))
            .copyWith(hour: 23, minute: 59, second: 59),
      ),
      HistoryRangeType.monthly => (
        DateTime(year, month, 1),
        DateTime(year, month + 1, 1).subtract(const Duration(seconds: 1)),
      ),
      HistoryRangeType.yearly => (
        DateTime(year, 1, 1),
        DateTime(year, 12, 31, 23, 59, 59),
      ),
    };
  }

  String get label => switch (type) {
    HistoryRangeType.daily => 'Hari ini',
    HistoryRangeType.weekly => 'Minggu ini',
    HistoryRangeType.monthly => 'Bulan ini',
    HistoryRangeType.yearly => 'Tahun ini',
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HistoryRange &&
          runtimeType == other.runtimeType &&
          type == other.type &&
          date.year == other.date.year &&
          date.month == other.date.month &&
          date.day == other.date.day;

  @override
  int get hashCode =>
      type.hashCode ^
      date.year.hashCode ^
      date.month.hashCode ^
      date.day.hashCode;
}
