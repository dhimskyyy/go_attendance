import 'package:flutter/material.dart';

/// Centralised colour tokens. Status colours follow the cross-screen
/// semantics defined in PRD §10.15.
class AppColors {
  const AppColors._();

  // Brand
  static const Color primary = Color(0xFF1F6FEB);
  static const Color primaryDark = Color(0xFF1857BD);
  static const Color secondary = Color(0xFF22C55E);

  // Status semantics (PRD §10.15)
  static const Color statusValid = Color(0xFF22C55E); // green
  static const Color statusWarning = Color(0xFFF59E0B); // amber
  static const Color statusError = Color(0xFFEF4444); // red
  static const Color statusNeutral = Color(0xFF9CA3AF); // grey
  static const Color statusInfo = Color(0xFF3B82F6); // blue

  // Surfaces
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceDim = Color(0xFFF3F4F6);
  static const Color outline = Color(0xFFE5E7EB);
  static const Color onSurfaceLight = Color(0xFF111827);
  static const Color onSurfaceMuted = Color(0xFF6B7280);

  // Dark surfaces
  static const Color surfaceDark = Color(0xFF0F172A);
  static const Color surfaceDimDark = Color(0xFF1F2937);
  static const Color onSurfaceDark = Color(0xFFF9FAFB);
}
