import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// ForgeRoom's "linen and clay" world: a warm linen ground, espresso ink,
/// a terracotta (clay) accent and an olive second accent, with room photos
/// carrying the mood.
///
/// The legacy names (forgeBlack, forgeAmber, green, ...) are kept so every
/// screen follows the palette; read them as their role, not their name.
class ForgeColors {
  ForgeColors._();

  // Roles.
  static const Color ink = Color(0xFF2B211A); // espresso: text, dark surfaces
  static const Color inkSoft = Color(0xFF6E5F52); // secondary text, 4.9:1 on linen
  static const Color chalk = Color(0xFFEFE6D8); // linen ground
  static const Color paper = Color(0xFFF8F3EA); // cards, sheets, fields
  static const Color line = Color(0xFFE0D4C2); // borders, dividers
  static const Color clay = Color(0xFFA84E2A); // primary action, links, focus
  static const Color clayDeep = Color(0xFF8A3E20);
  static const Color clayTint = Color(0xFFF2E0D3); // soft fills, selection
  static const Color olive = Color(0xFF5D6B3B); // second accent, success
  static const Color danger = Color(0xFFB42318);

  // Older role names, now on the new palette.
  static const Color green = clay;
  static const Color greenDeep = clayDeep;
  static const Color greenTint = clayTint;

  // Legacy aliases → roles.
  static const Color forgeBlack = ink;
  static const Color forgeCharcoal = Color(0xFF3A2E25);
  static const Color forgeAmber = clay;
  static const Color forgeRust = clayDeep;
  static const Color forgeCream = Color(0xFFFFF8F0); // text/icons on ink or clay
  static const Color forgeSlate = inkSoft;
  static const Color forgeError = danger;
  static const Color forgeSurface = chalk;
  static const Color forgeBorder = line;
  static const Color terracotta = ink; // splash ground
  static const Color splashCream = forgeCream;
}

/// Young Serif for display (titles 20sp and up), Albert Sans for everything a
/// user reads or taps. Young Serif ships one weight, so [display] always
/// draws it at its own weight (no faux bold) and caps negative tracking.
class ForgeType {
  ForgeType._();

  static TextStyle display({double? fontSize, FontWeight? fontWeight, Color? color, double? letterSpacing, double? height}) =>
      GoogleFonts.youngSerif(
        fontSize: fontSize,
        fontWeight: FontWeight.w400,
        color: color,
        height: height,
        letterSpacing: letterSpacing == null ? null : (letterSpacing < -0.4 ? -0.4 : letterSpacing),
      );

  static const ui = GoogleFonts.albertSans;

  /// Fraunces SemiBold, for step numerals only (bundled in assets/fonts).
  static TextStyle numeral({double? fontSize, Color? color}) =>
      GoogleFonts.fraunces(fontSize: fontSize, fontWeight: FontWeight.w600, height: 1, color: color);

  /// Tabular figures for prices, sizes, codes and counts.
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];
}

/// Spacing (4pt grid) and radius scale.
class ForgeSpace {
  ForgeSpace._();
  static const double xs = 4, sm = 8, md = 12, lg = 16, xl = 24, xxl = 32, xxxl = 48;
  static const double gutter = 20; // screen side padding
}

class ForgeRadius {
  ForgeRadius._();
  static const double chip = 12, control = 14, card = 20, sheet = 26;
}

/// Motion tokens (Emil Kowalski's ease-out curve; UI stays under 300ms).
class ForgeMotion {
  ForgeMotion._();
  static const Curve easeOut = Cubic(0.23, 1, 0.32, 1);
  static const Curve easeInOut = Cubic(0.77, 0, 0.175, 1);
  static const Curve drawer = Cubic(0.32, 0.72, 0, 1);
  static const Duration press = Duration(milliseconds: 120);
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration base = Duration(milliseconds: 240);
  static const Duration page = Duration(milliseconds: 300);
}

class AppTheme {
  AppTheme._();

  static ThemeData light() {
    final base = ThemeData.light(useMaterial3: true);
    const ui = ForgeType.ui;
    const display = ForgeType.display;
    const radiusControl = BorderRadius.all(Radius.circular(ForgeRadius.control));

    final textTheme = GoogleFonts.albertSansTextTheme(base.textTheme).copyWith(
      displayLarge: display(fontSize: 40, fontWeight: FontWeight.w700, height: 1.05, letterSpacing: -1.2, color: ForgeColors.ink),
      displayMedium: display(fontSize: 32, fontWeight: FontWeight.w700, height: 1.08, letterSpacing: -0.9, color: ForgeColors.ink),
      headlineLarge: display(fontSize: 28, fontWeight: FontWeight.w700, height: 1.1, letterSpacing: -0.7, color: ForgeColors.ink),
      headlineMedium: display(fontSize: 24, fontWeight: FontWeight.w700, height: 1.15, letterSpacing: -0.5, color: ForgeColors.ink),
      headlineSmall: display(fontSize: 20, fontWeight: FontWeight.w600, height: 1.2, letterSpacing: -0.3, color: ForgeColors.ink),
      titleLarge: ui(fontSize: 18, fontWeight: FontWeight.w700, height: 1.3, letterSpacing: -0.15, color: ForgeColors.ink),
      titleMedium: ui(fontSize: 16, fontWeight: FontWeight.w600, height: 1.35, letterSpacing: -0.15, color: ForgeColors.ink),
      titleSmall: ui(fontSize: 14, fontWeight: FontWeight.w600, height: 1.35, letterSpacing: -0.15, color: ForgeColors.ink),
      bodyLarge: ui(fontSize: 16, height: 1.5, letterSpacing: -0.15, color: ForgeColors.ink),
      bodyMedium: ui(fontSize: 14, height: 1.5, letterSpacing: -0.15, color: ForgeColors.ink),
      bodySmall: ui(fontSize: 12.5, height: 1.45, letterSpacing: -0.15, color: ForgeColors.inkSoft),
      labelLarge: ui(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.1),
      labelMedium: ui(fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: -0.05, color: ForgeColors.ink),
      labelSmall: ui(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: -0.05, color: ForgeColors.inkSoft),
    );

    const controlShape = StadiumBorder();
    const controlPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 15);
    const controlSize = Size(48, 54);

    return base.copyWith(
      scaffoldBackgroundColor: ForgeColors.chalk,
      colorScheme: const ColorScheme.light(
        primary: ForgeColors.ink,
        onPrimary: ForgeColors.forgeCream,
        secondary: ForgeColors.green,
        onSecondary: Colors.white,
        secondaryContainer: ForgeColors.greenTint,
        onSecondaryContainer: ForgeColors.greenDeep,
        surface: ForgeColors.chalk,
        onSurface: ForgeColors.ink,
        onSurfaceVariant: ForgeColors.inkSoft,
        surfaceContainerLowest: ForgeColors.paper,
        surfaceContainerLow: ForgeColors.paper,
        surfaceContainer: ForgeColors.paper,
        surfaceContainerHigh: ForgeColors.paper,
        outline: ForgeColors.line,
        outlineVariant: ForgeColors.line,
        error: ForgeColors.danger,
      ),
      textTheme: textTheme,
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: ForgeColors.green,
        selectionColor: ForgeColors.green.withValues(alpha: 0.22),
        selectionHandleColor: ForgeColors.green,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: ForgeColors.chalk,
        surfaceTintColor: Colors.transparent,
        foregroundColor: ForgeColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: display(color: ForgeColors.ink, fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.3),
      ),
      cardTheme: const CardThemeData(
        color: ForgeColors.paper,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(ForgeRadius.card)),
          side: BorderSide(color: ForgeColors.line),
        ),
      ),
      dividerTheme: const DividerThemeData(color: ForgeColors.line, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ForgeColors.paper,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: ui(fontSize: 16, color: ForgeColors.inkSoft),
        labelStyle: ui(fontSize: 15, color: ForgeColors.inkSoft),
        floatingLabelStyle: ui(fontSize: 14, fontWeight: FontWeight.w600, color: ForgeColors.ink),
        prefixIconColor: ForgeColors.inkSoft,
        suffixIconColor: ForgeColors.inkSoft,
        errorStyle: ui(fontSize: 12.5, color: ForgeColors.danger),
        border: const OutlineInputBorder(borderRadius: radiusControl, borderSide: BorderSide(color: ForgeColors.line)),
        enabledBorder: const OutlineInputBorder(borderRadius: radiusControl, borderSide: BorderSide(color: ForgeColors.line)),
        focusedBorder: const OutlineInputBorder(borderRadius: radiusControl, borderSide: BorderSide(color: ForgeColors.ink, width: 1.5)),
        errorBorder: const OutlineInputBorder(borderRadius: radiusControl, borderSide: BorderSide(color: ForgeColors.danger)),
        focusedErrorBorder: const OutlineInputBorder(borderRadius: radiusControl, borderSide: BorderSide(color: ForgeColors.danger, width: 1.5)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ForgeColors.clay,
          foregroundColor: ForgeColors.forgeCream,
          disabledBackgroundColor: ForgeColors.line,
          disabledForegroundColor: ForgeColors.inkSoft,
          elevation: 0,
          minimumSize: controlSize,
          padding: controlPadding,
          shape: controlShape,
          textStyle: ui(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: ForgeColors.clay,
          foregroundColor: ForgeColors.forgeCream,
          disabledBackgroundColor: ForgeColors.line,
          disabledForegroundColor: ForgeColors.inkSoft,
          minimumSize: controlSize,
          padding: controlPadding,
          shape: controlShape,
          textStyle: ui(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ForgeColors.ink,
          backgroundColor: ForgeColors.paper,
          side: const BorderSide(color: ForgeColors.line),
          minimumSize: controlSize,
          padding: controlPadding,
          shape: controlShape,
          textStyle: ui(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ForgeColors.green,
          minimumSize: const Size(48, 44),
          textStyle: ui(fontSize: 14.5, fontWeight: FontWeight.w600),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: ForgeColors.ink, minimumSize: const Size(48, 48)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: ForgeColors.paper,
        selectedColor: ForgeColors.ink,
        checkmarkColor: ForgeColors.forgeCream,
        side: const BorderSide(color: ForgeColors.line),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(ForgeRadius.chip))),
        labelStyle: ui(fontSize: 13.5, fontWeight: FontWeight.w600, color: ForgeColors.ink),
        secondaryLabelStyle: ui(fontSize: 13.5, fontWeight: FontWeight.w600, color: ForgeColors.forgeCream),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: ForgeColors.paper,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: Color(0x8016181B),
        showDragHandle: false,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(ForgeRadius.sheet)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: ForgeColors.paper,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(ForgeRadius.card))),
        titleTextStyle: display(fontSize: 20, fontWeight: FontWeight.w700, color: ForgeColors.ink),
        contentTextStyle: ui(fontSize: 15, height: 1.5, color: ForgeColors.inkSoft),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ForgeColors.ink,
        contentTextStyle: ui(fontSize: 14, color: ForgeColors.forgeCream),
        actionTextColor: const Color(0xFFF3C8A8),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(ForgeRadius.control))),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : ForgeColors.inkSoft),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? ForgeColors.green : ForgeColors.line),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? ForgeColors.ink : Colors.transparent),
        side: const BorderSide(color: ForgeColors.inkSoft, width: 1.5),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(4))),
      ),
      radioTheme: const RadioThemeData(fillColor: WidgetStatePropertyAll(ForgeColors.ink)),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: ForgeColors.ink,
        linearTrackColor: ForgeColors.line,
        circularTrackColor: Colors.transparent,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: ForgeColors.ink,
        unselectedLabelColor: ForgeColors.inkSoft,
        indicatorColor: ForgeColors.ink,
        dividerColor: ForgeColors.line,
        labelStyle: ui(fontSize: 14.5, fontWeight: FontWeight.w700),
        unselectedLabelStyle: ui(fontSize: 14.5, fontWeight: FontWeight.w500),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: ForgeColors.ink,
        titleTextStyle: ui(fontSize: 15.5, fontWeight: FontWeight.w600, color: ForgeColors.ink),
        subtitleTextStyle: ui(fontSize: 13, color: ForgeColors.inkSoft),
        minVerticalPadding: 12,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
      }),
    );
  }
}
