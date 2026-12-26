/// Industrial workshop theme inspired by brushed aluminium, steel & engineering blueprints.
library;

import 'package:flutter/material.dart';

class AluColors {
  static const steelNavy = Color(0xFF16324F);
  static const blueprintBlue = Color(0xFF1D4E89);
  static const brushedAluminium = Color(0xFFE6ECF2);
  static const workshopSlate = Color(0xFF334155);
  static const safetyAmber = Color(0xFFD97706);
  static const okGreen = Color(0xFF15803D);
  static const warnAmber = Color(0xFFB45309);
  static const errorRed = Color(0xFFB91C1C);
  static const darkSurface = Color(0xFF0F172A);
  static const darkCard = Color(0xFF1E293B);
}

class AppTheme {
  static ThemeData light(String lang) {
    final font = lang == 'ar' ? 'NotoNaskhArabic' : 'NotoSans';
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: AluColors.steelNavy,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFD6E4F0),
      onPrimaryContainer: Color(0xFF0D2137),
      secondary: AluColors.safetyAmber,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFFEF3C7),
      onSecondaryContainer: Color(0xFF78350F),
      tertiary: AluColors.blueprintBlue,
      onTertiary: Colors.white,
      error: AluColors.errorRed,
      onError: Colors.white,
      surface: Color(0xFFF3F6F9),
      onSurface: Color(0xFF0F172A),
      surfaceContainerHighest: Color(0xFFE2E8F0),
      onSurfaceVariant: Color(0xFF475569),
      outline: Color(0xFFCBD5E1),
      outlineVariant: Color(0xFFE2E8F0),
      shadow: Colors.black26,
    );
    return _build(scheme, font, Colors.white);
  }

  static ThemeData dark(String lang) {
    final font = lang == 'ar' ? 'NotoNaskhArabic' : 'NotoSans';
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: Color(0xFF60A5FA),
      onPrimary: Color(0xFF0B192C),
      primaryContainer: Color(0xFF1E3A5F),
      onPrimaryContainer: Color(0xFFDBEAFE),
      secondary: Color(0xFFF59E0B),
      onSecondary: Color(0xFF1F1300),
      secondaryContainer: Color(0xFF78350F),
      onSecondaryContainer: Color(0xFFFEF3C7),
      tertiary: Color(0xFF38BDF8),
      onTertiary: Color(0xFF082F49),
      error: Color(0xFFF87171),
      onError: Color(0xFF450A0A),
      surface: AluColors.darkSurface,
      onSurface: Color(0xFFF1F5F9),
      surfaceContainerHighest: Color(0xFF334155),
      onSurfaceVariant: Color(0xFFCBD5E1),
      outline: Color(0xFF475569),
      outlineVariant: Color(0xFF334155),
      shadow: Colors.black87,
    );
    return _build(scheme, font, AluColors.darkCard);
  }

  static ThemeData _build(ColorScheme scheme, String font, Color cardBg) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: font,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.brightness == Brightness.light ? AluColors.steelNavy : AluColors.darkCard,
        foregroundColor: Colors.white,
        elevation: 1,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0.5,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        margin: const EdgeInsets.symmetric(vertical: 4),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(88, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(88, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.brightness == Brightness.light ? Colors.white : const Color(0xFF172033),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        isDense: true,
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }
}
