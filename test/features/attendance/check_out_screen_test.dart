import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/constants/enums.dart';
import 'package:go_attendance/core/theme/app_theme.dart';
import 'package:go_attendance/features/attendance/presentation/screens/check_out_screen.dart';
import 'package:go_attendance/features/home/data/models/home_models.dart';
import 'package:go_attendance/features/home/domain/entities/school.dart';
import 'package:go_attendance/features/home/domain/entities/today_attendance.dart';
import 'package:go_attendance/features/home/presentation/providers/home_providers.dart';
import 'package:timezone/data/latest.dart' as tz;

Widget _wrap({
  required TodayAttendance today,
  required School school,
  DateTime? now,
}) {
  return ProviderScope(
    overrides: <Override>[
      schoolProvider.overrideWith((ref) => school),
      todayAttendanceProvider.overrideWith((ref) async => today),
      if (now != null)
        clockProvider.overrideWith((ref) => Stream<DateTime>.value(now)),
    ],
    child: MaterialApp(theme: AppTheme.light, home: const CheckOutScreen()),
  );
}

void main() {
  setUpAll(() {
    tz.initializeTimeZones();
  });

  final School school = SchoolModel.fromJson(<String, dynamic>{
    'id': 'school-1',
    'name': 'SMA Test',
    'latitude': -6.2,
    'longitude': 106.816666,
    'allowed_radius_m': 100,
    'timezone': 'Asia/Jakarta',
    'checkin_start': '06:00',
    'ontime_threshold': '07:15',
    'checkout_start': '16:00',
  }).toEntity();

  TodayAttendance today({bool checkedOut = false, bool hasCheckIn = true}) {
    return TodayAttendance(
      attendanceDate: DateTime(2026, 8, 11),
      checkInAt: hasCheckIn ? DateTime(2026, 8, 11, 7, 5) : null,
      checkOutAt: checkedOut ? DateTime(2026, 8, 11, 16, 17) : null,
      status: checkedOut
          ? AttendanceStatus.checkedOut
          : hasCheckIn
          ? AttendanceStatus.present
          : AttendanceStatus.late,
      processingStatus: ProcessingStatus.valid,
      distanceM: 12,
      attendanceId: 'att-1',
      workingDurationMin: checkedOut ? 552 : null,
    );
  }

  testWidgets('disables Check-Out button before 16:00 and shows helper text', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        today: today(),
        school: school,
        now: DateTime.utc(2026, 8, 11, 8, 59), // 15:59 Jakarta
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Check-Out'), findsOneWidget);
    expect(find.text('Tersedia mulai pukul 16:00'), findsOneWidget);
    final FilledButton button = tester.widget(find.byType(FilledButton));
    expect(button.onPressed, isNull);
  });

  testWidgets(
    'renders success view when already checked out with working duration',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        _wrap(today: today(checkedOut: true), school: school),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Presensi Pulang Berhasil'), findsOneWidget);
      expect(find.text('Status: checked_out'), findsOneWidget);
      expect(find.text('Durasi kerja: 9 jam 12 menit'), findsOneWidget);
    },
  );

  testWidgets('shows empty state when there is no attendance row today', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        today: TodayAttendance(
          attendanceDate: DateTime(2026, 8, 11),
          status: AttendanceStatus.present,
          processingStatus: ProcessingStatus.valid,
        ),
        school: school,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Belum ada data presensi hari ini.'), findsOneWidget);
  });

  testWidgets(
    'allows check-out for a late day without check-in (BR-20 updated)',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        _wrap(today: today(hasCheckIn: false), school: school),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Check-Out'), findsOneWidget);
      expect(find.text('Terlambat'), findsOneWidget);
      expect(find.text('Jam masuk'), findsOneWidget);
      expect(find.text('Ringkasan presensi masuk'), findsOneWidget);
    },
  );

  testWidgets('shows auto-checkout message when status is auto_checkout', (
    WidgetTester tester,
  ) async {
    final TodayAttendance autoCheckedOut = TodayAttendance(
      attendanceDate: DateTime(2026, 8, 11),
      checkInAt: DateTime(2026, 8, 11, 7, 5),
      checkOutAt: DateTime(2026, 8, 12, 4, 0),
      status: AttendanceStatus.autoCheckout,
      processingStatus: ProcessingStatus.valid,
      distanceM: 12,
      attendanceId: 'att-1',
      workingDurationMin: 1260,
    );
    await tester.pumpWidget(_wrap(today: autoCheckedOut, school: school));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(
      find.text(
        'Presensi pulang sudah tercatat otomatis oleh sistem pada pukul 04:00.',
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.bedtime_outlined), findsOneWidget);
  });
}
