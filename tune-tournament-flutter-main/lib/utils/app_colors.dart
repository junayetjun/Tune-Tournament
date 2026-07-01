import 'package:flutter/material.dart';

class AppColors {
  // Brand Colors
  static const Color primaryPurple = Color(0xFF6200EE);
  static const Color neonBlue = Color(0xFF03DAC6);
  static const Color mintGreen = Color(0xFF8AFFE5);
  static const Color deepPurple = Color(0xFF3700B3);
  
  // Backgrounds
  static const Color backgroundLight = Colors.white;
  static const Color surfaceLight = Color(0xFFF8F8F8);
  static const Color cardLight = Color(0xFFF2F2F2);
  static const Color backgroundDark = Color(0xFF121212);
  static const Color surfaceDark = Color(0xFF1E1E1E);
  static const Color cardDark = Color(0xFF2C2C2C);
  
  // Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [primaryPurple, deepPurple],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient mintGradient = LinearGradient(
    colors: [Color(0xFF9FFB9F), Color(0xFFA2E9EB)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );
  
  static const LinearGradient glassGradient = LinearGradient(
    colors: [Color(0x1AFFFFFF), Color(0x0DFFFFFF)], // white10, white05 equivalent
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Text
  static const Color textPrimary = Colors.black;
  static const Color textSecondary = Color(0xFF707070);
  static const Color textGrey = Color(0xFFACACAC);
  
  // Custom Opacity Whites
  static const Color white05 = Color(0x0DFFFFFF);
  static const Color white10 = Color(0x1AFFFFFF);
  static const Color white20 = Color(0x33FFFFFF);
}
