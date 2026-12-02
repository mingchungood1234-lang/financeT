import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// High-Contrast WCAG-Accessible Light Mode Fintech Theme (Calm Teal & Deep Navy)
class AppTheme {
  // Exact Color Tokens
  static const Color canvasBackground = Color(0xFFF8FAFC); // Cool Off-White
  static const Color cardSurface = Color(0xFFFFFFFF);
  static const Color borderColor = Color(0xFFE2E8F0);
  static const Color deepNavy = Color(0xFF0F172A); // Primary Brand / Hero Header
  static const Color calmTeal = Color(0xFF0D9488); // Interactive Accent & Primary Buttons
  static const Color calmTealSoft = Color(0xFFCCFBF1); // Soft Badge Fill

  static const Color primaryText = Color(0xFF0F172A);
  static const Color secondaryText = Color(0xFF475569);

  // Semantic Money Badges (Foreground + Soft Background)
  static const Color inflowGreen = Color(0xFF059669);
  static const Color inflowBg = Color(0xFFECFDF5);

  static const Color outflowRed = Color(0xFFE11D48);
  static const Color outflowBg = Color(0xFFFFF1F2);

  static const Color transferBlue = Color(0xFF0284C7);
  static const Color transferBg = Color(0xFFF0F9FF);

  static const Color warningAmber = Color(0xFFD97706);
  static const Color warningBg = Color(0xFFFFFBEB);

  static TextStyle tabularNumber(TextStyle? base) {
    return (base ?? const TextStyle()).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static ThemeData light() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: calmTeal,
      onPrimary: Colors.white,
      primaryContainer: calmTealSoft,
      onPrimaryContainer: deepNavy,
      secondary: deepNavy,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFE2E8F0),
      onSecondaryContainer: deepNavy,
      tertiary: transferBlue,
      onTertiary: Colors.white,
      error: outflowRed,
      onError: Colors.white,
      surface: cardSurface,
      onSurface: primaryText,
      surfaceContainerHighest: Color(0xFFF1F5F9),
      onSurfaceVariant: secondaryText,
      outline: borderColor,
      outlineVariant: Color(0xFFCBD5E1),
      shadow: Color(0x140F172A),
      scrim: Color(0x520F172A),
      inverseSurface: deepNavy,
      onInverseSurface: Colors.white,
      inversePrimary: calmTealSoft,
    );

    final baseText = GoogleFonts.plusJakartaSansTextTheme().apply(
      bodyColor: primaryText,
      displayColor: primaryText,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: canvasBackground,
      textTheme: baseText,
      dividerColor: borderColor,
      cardTheme: CardThemeData(
        elevation: 0,
        color: cardSurface,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: borderColor, width: 1),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: cardSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          side: BorderSide(color: borderColor, width: 1),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: canvasBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: primaryText),
        titleTextStyle: baseText.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          color: primaryText,
          letterSpacing: -0.3,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: calmTeal,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: baseText.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: deepNavy,
          side: const BorderSide(color: borderColor, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: baseText.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: calmTeal,
        foregroundColor: Colors.white,
        elevation: 2,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardSurface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: calmTealSoft,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: calmTeal);
          }
          return const IconThemeData(color: secondaryText);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return baseText.labelSmall?.copyWith(
              color: deepNavy,
              fontWeight: FontWeight.w700,
            );
          }
          return baseText.labelSmall?.copyWith(
            color: secondaryText,
            fontWeight: FontWeight.w500,
          );
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: cardSurface,
        selectedColor: calmTealSoft,
        side: const BorderSide(color: borderColor),
        labelStyle: baseText.labelMedium?.copyWith(color: primaryText, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardSurface,
        hintStyle: baseText.bodyMedium?.copyWith(color: secondaryText),
        labelStyle: baseText.bodyMedium?.copyWith(color: secondaryText),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: calmTeal, width: 1.6),
        ),
      ),
    );
  }
}
