import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// BudgetMind Color System
/// Dark mode is primary; light mode is inverted
class BudgetMindColors {
  // Primary colors
  static const Color bgBase = Color(0xFF0F1410); // Near-black with forest green whisper
  static const Color bgDark = Color(0xFF0F1410);
  static const Color surface = Color(0xFF1A211C); // Card/panel base
  static const Color primary = Color(0xFF1F7A5C); // Emerald brand
  static const Color accent = Color(0xFFE3B341); // Gold - savings & milestones
  static const Color warning = Color(0xFFE3B341);
  static const Color danger = Color(0xFFC2483B); // Brick - warnings
  static const Color info = Color(0xFF5B8AA6); // Dusty blue - pending status

  // Text colors
  static const Color textPrimary = Color(0xFFECEFEA); // Soft warm white
  static const Color textMuted = Color(0xFF8B968E); // Secondary text
  
  // Light mode
  static const Color bgLight = Color(0xFFF1F4F0); // Cool sage-white
  static const Color textLightPrimary = Color(0xFF1A211C);
  static const Color textLightMuted = Color(0xFF6B7A6E);
}

class BudgetMindTheme {
  static TextStyle get dataStyle => GoogleFonts.jetBrainsMono(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: BudgetMindColors.textPrimary,
      );

  static ThemeData darkTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: BudgetMindColors.bgBase,
      
      // Color scheme
      colorScheme: ColorScheme.dark(
        primary: BudgetMindColors.primary,
        secondary: BudgetMindColors.accent,
        surface: BudgetMindColors.surface.withOpacity(0.90),
        error: BudgetMindColors.danger,
        outline: BudgetMindColors.textMuted,
      ),

      // Typography
      textTheme: TextTheme(
        // Display - Space Grotesk
        displayLarge: GoogleFonts.spaceGrotesk(
          fontSize: 48,
          fontWeight: FontWeight.bold,
          color: BudgetMindColors.textPrimary,
        ),
        displayMedium: GoogleFonts.spaceGrotesk(
          fontSize: 36,
          fontWeight: FontWeight.bold,
          color: BudgetMindColors.textPrimary,
        ),
        displaySmall: GoogleFonts.spaceGrotesk(
          fontSize: 28,
          fontWeight: FontWeight.bold,
          color: BudgetMindColors.textPrimary,
        ),

        // Headline - Space Grotesk
        headlineLarge: GoogleFonts.spaceGrotesk(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: BudgetMindColors.textPrimary,
        ),
        headlineMedium: GoogleFonts.spaceGrotesk(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: BudgetMindColors.textPrimary,
        ),
        headlineSmall: GoogleFonts.spaceGrotesk(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: BudgetMindColors.textPrimary,
        ),

        // Title - Inter
        titleLarge: GoogleFonts.inter(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: BudgetMindColors.textPrimary,
        ),
        titleMedium: GoogleFonts.inter(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: BudgetMindColors.textPrimary,
        ),
        titleSmall: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: BudgetMindColors.textPrimary,
        ),

        // Body - Inter
        bodyLarge: GoogleFonts.inter(
          fontSize: 16,
          fontWeight: FontWeight.normal,
          color: BudgetMindColors.textPrimary,
        ),
        bodyMedium: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.normal,
          color: BudgetMindColors.textPrimary,
        ),
        bodySmall: GoogleFonts.inter(
          fontSize: 12,
          fontWeight: FontWeight.normal,
          color: BudgetMindColors.textMuted,
        ),

        // Label - Inter
        labelLarge: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: BudgetMindColors.textPrimary,
        ),
        labelMedium: GoogleFonts.inter(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: BudgetMindColors.textMuted,
        ),
        labelSmall: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: BudgetMindColors.textMuted,
        ),
      ),

      // App bar
      appBarTheme: AppBarTheme(
        backgroundColor: BudgetMindColors.bgBase,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.spaceGrotesk(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: BudgetMindColors.textPrimary,
        ),
      ),

      // Card theme
      cardTheme: CardTheme(
        color: BudgetMindColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),

      // Button themes
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: BudgetMindColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: BudgetMindColors.primary,
          side: const BorderSide(color: BudgetMindColors.primary),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      // Input decoration theme
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: BudgetMindColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: BudgetMindColors.textMuted, width: 0.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: BudgetMindColors.textMuted, width: 0.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: BudgetMindColors.primary, width: 1.5),
        ),
        hintStyle: GoogleFonts.inter(
          color: BudgetMindColors.textMuted,
          fontSize: 14,
        ),
        labelStyle: GoogleFonts.inter(
          color: BudgetMindColors.textPrimary,
          fontSize: 14,
        ),
      ),

      // Floating action button
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: BudgetMindColors.primary,
        foregroundColor: Colors.white,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }

  static ThemeData lightTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: BudgetMindColors.bgLight,
      
      colorScheme: const ColorScheme.light(
        primary: BudgetMindColors.primary,
        secondary: BudgetMindColors.accent,
        surface: Colors.white,
        error: BudgetMindColors.danger,
        outline: BudgetMindColors.textLightMuted,
      ),

      textTheme: TextTheme(
        displayLarge: GoogleFonts.spaceGrotesk(
          fontSize: 48,
          fontWeight: FontWeight.bold,
          color: BudgetMindColors.textLightPrimary,
        ),
        displayMedium: GoogleFonts.spaceGrotesk(
          fontSize: 36,
          fontWeight: FontWeight.bold,
          color: BudgetMindColors.textLightPrimary,
        ),
        headlineLarge: GoogleFonts.spaceGrotesk(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: BudgetMindColors.textLightPrimary,
        ),
        bodyLarge: GoogleFonts.inter(
          fontSize: 16,
          fontWeight: FontWeight.normal,
          color: BudgetMindColors.textLightPrimary,
        ),
        bodyMedium: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.normal,
          color: BudgetMindColors.textLightPrimary,
        ),
        bodySmall: GoogleFonts.inter(
          fontSize: 12,
          fontWeight: FontWeight.normal,
          color: BudgetMindColors.textLightMuted,
        ),
      ),
    );
  }
}
