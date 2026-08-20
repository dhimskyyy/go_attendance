import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/routing/routes.dart';
import '../../../../core/utils/logger.dart';
import '../../../../services/face_service.dart';
import '../../../../services/location_service.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../../attendance/domain/entities/attendance.dart';
import '../../../attendance/presentation/providers/check_in_controller.dart';
import '../../../attendance/presentation/providers/check_out_controller.dart';
import '../../../auth/presentation/widgets/failure_messages.dart';
import '../../../home/domain/value_objects/geo_point.dart';
import '../../../home/presentation/providers/home_providers.dart';

const int kMaxCheckInRadiusM = 1000;

class FaceVerificationScreen extends ConsumerStatefulWidget {
  const FaceVerificationScreen({super.key});

  @override
  ConsumerState<FaceVerificationScreen> createState() =>
      _FaceVerificationScreenState();
}

class _FaceVerificationScreenState
    extends ConsumerState<FaceVerificationScreen> {
  String _instruction =
      'Posisikan wajah Anda di tengah bingkai dan tersenyumlah.';
  bool _isProcessing = false;
  bool _isInit = false;
  String? _initError;

  bool get _isCheckOut {
    try {
      return GoRouterState.of(context).uri.queryParameters['type'] ==
          'checkout';
    } catch (_) {
      return false;
    }
  }

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      final FaceService faceService = ref.read(faceServiceProvider);
      await faceService.initialize();
      if (mounted) {
        setState(() {
          _isInit = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _initError = e.toString();
          _instruction = 'Gagal mengakses kamera.';
        });
      }
    }
  }

  Future<void> _captureAndVerify() async {
    if (_isProcessing) return;
    AppLogger.info('face_verify', 'Starting _captureAndVerify');

    setState(() {
      _isProcessing = true;
      _instruction = 'Memindai wajah... Mohon tunggu...';
    });

    try {
      final FaceService faceService = ref.read(faceServiceProvider);
      final FaceResult result = await faceService.verify();

      if (!result.passed) {
        throw FaceFailure(result.reason ?? 'Gagal memverifikasi wajah.');
      }

      setState(() {
        _instruction = 'Mengunggah foto dan mengirim data presensi...';
      });

      final LocationService locationService = ref.read(locationServiceProvider);
      final GeoPoint point = await locationService.current();
      final school = await ref.read(schoolProvider.future);
      final GeoPoint schoolPoint = GeoPoint(
        lat: school.latitude,
        lng: school.longitude,
      );
      final double distance = point.distanceTo(schoolPoint);

      if (distance.round() > kMaxCheckInRadiusM) {
        throw const ValidationFailure(
          'Anda berada di luar jangkauan, mohon coba lagi',
          ValidationReason.outOfRange,
        );
      }

      if (_isCheckOut) {
        final today = await ref.read(todayAttendanceProvider.future);
        if (today.attendanceId == null) {
          throw const ValidationFailure(
            'Belum ada data presensi hari ini.',
            ValidationReason.noCheckIn,
          );
        }
        final String? attendanceId = today.attendanceId;
        if (attendanceId == null) {
          throw const ValidationFailure(
            'Data presensi tidak ditemukan.',
            ValidationReason.noCheckIn,
          );
        }
        await ref
            .read(checkOutControllerProvider.notifier)
            .submit(
              attendanceId: attendanceId,
              lat: point.lat,
              lng: point.lng,
              photoBytes: result.jpegBytes,
            );
        final AsyncValue<Attendance?> state = ref.read(
          checkOutControllerProvider,
        );
        if (state.hasError) throw state.error!;
        final Attendance? att = state.value;
        if (att != null && mounted) {
          _showSuccessDialog(att, isCheckout: true);
        }
      } else {
        await ref
            .read(checkInControllerProvider.notifier)
            .submit(
              lat: point.lat,
              lng: point.lng,
              distance: distance.round(),
              photoBytes: result.jpegBytes,
            );
        final AsyncValue<Attendance?> state = ref.read(
          checkInControllerProvider,
        );
        if (state.hasError) throw state.error!;
        final Attendance? att = state.value;
        if (att != null && mounted) {
          _showSuccessDialog(att, isCheckout: false);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          final String errorMsg = e is Failure
              ? FailureMessages.toMessage(e)
              : e.toString();
          _instruction = errorMsg;
        });
      }
    }
  }

  void _showSuccessDialog(Attendance attendance, {required bool isCheckout}) {
    Timer? autoCloseTimer;
    autoCloseTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      Navigator.of(context).pop();
      context.go(Routes.home);
    });

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: <Widget>[
              Icon(
                Icons.check_circle,
                color: isCheckout ? Colors.blue : Colors.green,
                size: 28,
              ),
              const SizedBox(width: 8),
              Text(
                isCheckout ? 'Presensi Pulang Berhasil' : 'Presensi Berhasil',
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (!isCheckout) ...<Widget>[
                Text(
                  'Status: ${attendance.status == AttendanceStatus.late ? "Terlambat" : "Hadir (Tepat Waktu)"}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: attendance.status == AttendanceStatus.late
                        ? Colors.orange
                        : Colors.green,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Waktu: ${attendance.checkInAt != null ? _formatTime(attendance.checkInAt!) : "-"}',
                ),
                const SizedBox(height: 8),
                Text('Jarak: ${attendance.distanceM}m dari sekolah'),
                const SizedBox(height: 12),
                const Text('Foto bukti kehadiran berhasil diunggah.'),
              ] else ...<Widget>[
                Text(
                  'Status: checked_out',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.blue.shade700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Waktu: ${attendance.checkOutAt != null ? _formatTime(attendance.checkOutAt!) : "-"}',
                ),
                const SizedBox(height: 8),
                Text(
                  'Durasi kerja: ${_formatDuration(attendance.workingDurationMin)}',
                ),
                const SizedBox(height: 12),
                const Text('Foto bukti kepulangan berhasil diunggah.'),
              ],
            ],
          ),
          actions: <Widget>[
            TextButton(
              style: ButtonStyle(
                minimumSize: WidgetStateProperty.all(const Size(48, 48)),
              ),
              onPressed: () {
                autoCloseTimer?.cancel();
                Navigator.of(context).pop();
                if (mounted) {
                  context.go(Routes.home);
                }
              },
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  }

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _formatDuration(int? minutes) {
    if (minutes == null) return '-';
    final int hours = minutes ~/ 60;
    final int mins = minutes % 60;
    return '$hours jam $mins menit';
  }

  @override
  Widget build(BuildContext context) {
    // Watch both controllers to keep them alive while this screen is mounted
    // so the success/error state is not lost.
    ref.watch(checkInControllerProvider);
    ref.watch(checkOutControllerProvider);

    final FaceService faceService = ref.watch(faceServiceProvider);
    final controller = faceService.controller;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isCheckOut ? 'Verifikasi Wajah Pulang' : 'Verifikasi Wajah',
        ),
      ),
      body: _initError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 48,
                    ),
                    const SizedBox(height: 16),
                    Text(_instruction, textAlign: TextAlign.center),
                    const SizedBox(height: 24),
                    PrimaryButton(
                      label: 'Retry',
                      onPressed: () {
                        setState(() {
                          _initError = null;
                        });
                        _initCamera();
                      },
                    ),
                  ],
                ),
              ),
            )
          : Stack(
              children: <Widget>[
                if (_isInit &&
                    controller != null &&
                    controller.value.isInitialized)
                  Positioned.fill(
                    child: FittedBox(
                      fit: BoxFit.cover,
                      child: SizedBox(
                        width: controller.value.previewSize?.height ?? 480,
                        height: controller.value.previewSize?.width ?? 640,
                        child: CameraPreview(controller),
                      ),
                    ),
                  )
                else
                  const Positioned.fill(
                    child: Center(child: CircularProgressIndicator()),
                  ),
                Positioned.fill(
                  child: CustomPaint(painter: FaceOverlayPainter()),
                ),
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: 120,
                  child: Card(
                    color: Colors.black87,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_isProcessing)
                            const CircularProgressIndicator()
                          else
                            const Icon(
                              Icons.face,
                              color: Colors.blueAccent,
                              size: 28,
                            ),
                          const SizedBox(height: 12),
                          Text(
                            _instruction,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: 40,
                  child: PrimaryButton(
                    label: 'Ambil Foto & Verifikasi',
                    icon: Icons.camera_alt,
                    onPressed: _isProcessing ? null : _captureAndVerify,
                  ),
                ),
              ],
            ),
    );
  }
}

class FaceOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black54
      ..style = PaintingStyle.fill;

    final bgPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));

    final RRect squircle = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height * 0.43),
        width: size.width * 0.76,
        height: size.width * 0.95,
      ),
      const Radius.circular(32),
    );

    final squirclePath = Path()..addRRect(squircle);

    final cutoutPath = Path.combine(
      PathOperation.difference,
      bgPath,
      squirclePath,
    );
    canvas.drawPath(cutoutPath, paint);

    final borderPaint = Paint()
      ..color = Colors.blueAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    canvas.drawRRect(squircle, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
