import 'package:flutter/material.dart';

/// M7 stub.
class TeacherDetailScreen extends StatelessWidget {
  const TeacherDetailScreen({required this.id, super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Teacher detail')),
      body: Center(child: Text('Teacher $id — coming in M7')),
    );
  }
}
