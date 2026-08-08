import 'package:flutter/material.dart';

/// M5 stub.
class AttendanceDetailScreen extends StatelessWidget {
  const AttendanceDetailScreen({required this.id, super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Attendance detail')),
      body: Center(child: Text('Detail $id — coming in M5')),
    );
  }
}
