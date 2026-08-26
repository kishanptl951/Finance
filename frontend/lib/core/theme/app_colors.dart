import 'package:flutter/material.dart';

class AppColors {
  // Brand Palette
  static const Color primary = Color(0xFF7E22CE); // Purple Theme
  static const Color primaryLight = Color(0xFFA855F7);
  static const Color primaryDark = Color(0xFF581C87);
  
  static const Color secondary = Color(0xFF0F172A); // Deep Slate Grey
  static const Color accent = Color(0xFF6366F1); // Indigo Accent

  // Semantic Status Colors
  static const Color pending = Color(0xFFEF4444); // Red for Pending Payments
  static const Color success = Color(0xFF22C55E); // Green for Profit / Done / Renewed
  static const Color warning = Color(0xFFF59E0B); // Yellow for Due Soon FDs
  static const Color active = Color(0xFF3B82F6); // Blue for Active FDs

  // Light Mode Layout
  static const Color bgLight = Color(0xFFF8FAFC);
  static const Color cardLight = Colors.white;
  static const Color textPrimaryLight = Color(0xFF0F172A);
  static const Color textSecondaryLight = Color(0xFF64748B);

  // Dark Mode Layout (Glassmorphism & premium feel)
  static const Color bgDark = Color(0xFF0B0F19);
  static const Color cardDark = Color(0xFF1E293B);
  static const Color textPrimaryDark = Color(0xFFF8FAFC);
  static const Color textSecondaryDark = Color(0xFF94A3B8);

  // Borders
  static const Color borderLight = Color(0xFFE2E8F0);
  static const Color borderDark = Color(0xFF334155);
}
