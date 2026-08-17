import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Background & Surface Tokens
  static const Color background = Color(0xFFF6F5FB);
  static const Color cardSurface = Color(0xFFFFFFFF);
  static const Color sidebarSurface = Color(0xFFFAF9FE);

  // Primary & Accent Colors
  static const Color primary = Color(0xFF7C6CE7);
  static const Color primaryLight = Color(0xFF9687F5);
  static const Color primaryDark = Color(0xFF6353D1);
  static const Color primaryContainer = Color(0xFFF0EDFF);

  static const Color secondaryPink = Color(0xFFFF8FA3);
  static const Color secondaryPinkLight = Color(0xFFFFF0F3);

  static const Color accentPeach = Color(0xFFFFB703);
  static const Color accentPeachLight = Color(0xFFFFF7E6);

  static const Color accentMint = Color(0xFF2EC4B6);
  static const Color accentMintLight = Color(0xFFE8FAF8);

  static const Color accentBlue = Color(0xFF48CAE4);
  static const Color accentBlueLight = Color(0xFFE6F8FF);

  // Text Colors
  static const Color textPrimary = Color(0xFF2C2A4A);
  static const Color textSecondary = Color(0xFF7D7A9E);
  static const Color textMuted = Color(0xFFA5A2C2);

  // Priority Pill Colors
  // IMP (High)
  static const Color priorityImpBg = Color(0xFFFFE8EC);
  static const Color priorityImpText = Color(0xFFFF4D6D);

  // NOT-IMP (Low)
  static const Color priorityNotImpBg = Color(0xFFE8FAF8);
  static const Color priorityNotImpText = Color(0xFF2EC4B6);

  // NEED-TO-COMPLETE (Medium)
  static const Color priorityNeedBg = Color(0xFFFFF3D6);
  static const Color priorityNeedText = Color(0xFFFF9F43);

  // Soft Dual Neumorphic Shadows
  static List<BoxShadow> get softShadow => const [
        BoxShadow(
          color: Color(0xFFFFFFFF),
          offset: Offset(-4, -4),
          blurRadius: 10,
        ),
        BoxShadow(
          color: Color(0x147C6CE7),
          offset: Offset(6, 6),
          blurRadius: 14,
        ),
      ];

  static List<BoxShadow> get buttonShadow => const [
        BoxShadow(
          color: Color(0x407C6CE7),
          offset: Offset(0, 6),
          blurRadius: 14,
        ),
      ];
}
