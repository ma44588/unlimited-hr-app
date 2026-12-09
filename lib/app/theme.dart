import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Unlimited Solutions brand, same tokens as the interactive prototype.
class Brand {
  static const p9 = Color(0xFF2E1147);
  static const deep = Color(0xFF421C63);
  static const purple = Color(0xFF6A3A88);
  static const magenta = Color(0xFF8E3A6E);
  static const charcoal = Color(0xFF575656);

  static const bg = Color(0xFFF4F1F8);
  static const ink = Color(0xFF1C1624);
  static const muted = Color(0xFF5F5869);
  static const line = Color(0xFFEEE8F3);
  static const tint = Color(0xFFF3ECF8);
  static const tintInk = Color(0xFF5B2F7C);
  static const field = Color(0xFFE4DCEC);

  static const ok = Color(0xFF1F7A4D);
  static const okBg = Color(0xFFE7F5EE);
  static const wait = Color(0xFF8A4F00);
  static const waitBg = Color(0xFFFFF4E0);
  static const no = Color(0xFFB3261E);
  static const noBg = Color(0xFFFDECEC);

  static const grad = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [deep, purple, magenta],
    stops: [0, .55, 1],
  );

  static const aura = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF3A1758), Color(0xFF55287A), Color(0xFF73407F), Color(0x00F4F1F8)],
    stops: [0, .4, .62, 1],
  );

  static const loginBg = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [p9, deep, purple, magenta],
    stops: [0, .4, .78, 1],
  );

  static const shadow = [
    BoxShadow(color: Color(0x383A1758), blurRadius: 32, offset: Offset(0, 12), spreadRadius: -14),
  ];
}

class AppTheme {
  static ThemeData light() {
    final base = GoogleFonts.ibmPlexSansArabicTextTheme();
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: Brand.deep, primary: Brand.deep, secondary: Brand.magenta),
      scaffoldBackgroundColor: Brand.bg,
      textTheme: base.apply(bodyColor: Brand.ink, displayColor: Brand.ink),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: Brand.p9),
    );
  }
}
