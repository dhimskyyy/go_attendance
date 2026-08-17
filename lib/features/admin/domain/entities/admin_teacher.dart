class AdminTeacher {
  const AdminTeacher({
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

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AdminTeacher &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}
