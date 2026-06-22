import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ForgeColors {
  ForgeColors._();
  static const Color forgeBlack = Color(0xFF101010);
  static const Color forgeCharcoal = Color(0xFF1C1C1C);
  static const Color forgeAmber = Color(0xFFD18B43);
  static const Color forgeCream = Color(0xFFF5EFE6);
  static const Color forgeSlate = Color(0xFF8A8A8A);
  static const Color forgeRust = Color(0xFFB35C2F);
  static const Color forgeError = Color(0xFFCF4646);
  static const Color forgeSurface = Color(0xFFFAF7F2);
  static const Color forgeBorder = Color(0xFFE5E0D6);

  // Splash screen (terracotta "type-in") palette.
  static const Color terracotta = Color(0xFFC0673E); // splash background
  static const Color splashCream = Color(0xFFF6ECDC); // splash brand/cursor/spinner
}

class AppTheme {
  AppTheme._();

  static ThemeData light() {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: ForgeColors.forgeSurface,
      colorScheme: const ColorScheme.light(
        primary: ForgeColors.forgeBlack,
        secondary: ForgeColors.forgeAmber,
        surface: ForgeColors.forgeSurface,
        error: ForgeColors.forgeError,
        onPrimary: ForgeColors.forgeCream,
        onSecondary: ForgeColors.forgeBlack,
        onSurface: ForgeColors.forgeBlack,
      ),
      textTheme: GoogleFonts.interTextTheme(base.textTheme).copyWith(
        displayLarge: GoogleFonts.playfairDisplay(
          fontSize: 36, fontWeight: FontWeight.w700, color: ForgeColors.forgeBlack,
        ),
        headlineMedium: GoogleFonts.playfairDisplay(
          fontSize: 24, fontWeight: FontWeight.w600, color: ForgeColors.forgeBlack,
        ),
        titleLarge: GoogleFonts.inter(
          fontSize: 18, fontWeight: FontWeight.w600, color: ForgeColors.forgeBlack,
        ),
        bodyLarge: GoogleFonts.inter(fontSize: 15, color: ForgeColors.forgeBlack),
        bodyMedium: GoogleFonts.inter(fontSize: 14, color: ForgeColors.forgeBlack),
        bodySmall: GoogleFonts.inter(fontSize: 12, color: ForgeColors.forgeSlate),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: ForgeColors.forgeSurface,
        foregroundColor: ForgeColors.forgeBlack,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: GoogleFonts.playfairDisplay(
          color: ForgeColors.forgeBlack, fontSize: 20, fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: const CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ForgeColors.forgeBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ForgeColors.forgeBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ForgeColors.forgeAmber, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ForgeColors.forgeBlack,
          foregroundColor: ForgeColors.forgeCream,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}