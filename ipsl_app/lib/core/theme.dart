import 'package:flutter/material.dart';

/// Brand palette inspired by the Sierra Leone flag.
class Brand {
  static const green = Color(0xFF0E7A4F);
  static const greenDeep = Color(0xFF064E3B);
  static const blue = Color(0xFF1D6FD8);
  static const navy = Color(0xFF0B1E3A);
  static const gold = Color(0xFFF2B33D);
  static const danger = Color(0xFFDC3545);

  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF064E3B), Color(0xFF0E7A4F), Color(0xFF1D6FD8)],
  );
}

const kFont = 'PlusJakartaSans';

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: Brand.green,
    brightness: b,
    primary: dark ? const Color(0xFF34D399) : Brand.green,
    secondary: Brand.blue,
    tertiary: Brand.gold,
    surface: dark ? const Color(0xFF0F172A) : Colors.white,
  );
  final text = (dark ? ThemeData.dark().textTheme : ThemeData.light().textTheme).apply(fontFamily: kFont);
  final radius = BorderRadius.circular(14);
  return ThemeData(
    useMaterial3: true,
    fontFamily: kFont,
    colorScheme: scheme,
    brightness: b,
    textTheme: text.copyWith(
      displaySmall: text.displaySmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
      headlineMedium: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
      headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    ),
    scaffoldBackgroundColor: dark ? const Color(0xFF070D1A) : const Color(0xFFF4F7FB),
    cardTheme: CardThemeData(
      elevation: 0,
      color: dark ? const Color(0xFF111A2E) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: dark ? Colors.white10 : const Color(0xFFE6EBF2)),
      ),
      margin: EdgeInsets.zero,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF0B1324) : const Color(0xFFF8FAFC),
      border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: dark ? Colors.white12 : const Color(0xFFE2E8F0))),
      enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: dark ? Colors.white12 : const Color(0xFFE2E8F0))),
      focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: scheme.primary, width: 2)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontFamily: kFont, fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontFamily: kFont, fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    chipTheme: ChipThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))),
    dividerTheme: DividerThemeData(color: dark ? Colors.white10 : const Color(0xFFE6EBF2)),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: dark ? Colors.white : Brand.navy),
    ),
  );
}
