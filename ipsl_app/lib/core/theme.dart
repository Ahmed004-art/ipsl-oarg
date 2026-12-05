import 'package:flutter/material.dart';

/// "Civic Registry" design system.
/// Colours of the Sierra Leone flag (green · white · blue), flat surfaces,
/// hairline rules, a serif for headings and IBM Plex for interface text.
class Brand {
  // Flag colours
  static const flagGreen = Color(0xFF1EB53A);
  static const flagBlue = Color(0xFF0072C6);

  // Working palette (taken from the SLIPR logo: navy, flag green, flag blue)
  static const navyBrand = Color(0xFF0F2D5C);   // primary — logo navy
  static const green = Color(0xFF0F2D5C);       // primary actions (legacy name kept for call sites)
  static const greenDeep = Color(0xFF0A1F42);   // footer / emphasis
  static const greenTint = Color(0xFFE9EEF6);   // selected backgrounds (navy tint)
  static const success = Color(0xFF138A3E);     // registered / confirmed
  static const successTint = Color(0xFFE6F4EB);
  static const blue = Color(0xFF0072C6);        // links, secondary actions
  static const blueTint = Color(0xFFE6F1FA);
  static const navy = Color(0xFF14213A);        // body ink
  static const gold = flagGreen;                // legacy accent name → flag green
  static const danger = Color(0xFFB42318);
  static const warning = Color(0xFFB54708);
  static const line = Color(0xFFDDE3EC);        // hairline rules
  static const paper = Color(0xFFF5F7FA);       // page background
  static const muted = Color(0xFF5A6578);       // secondary text

  /// Kept for compatibility: a flat fill (no gradients in this system).
  static const heroGradient = LinearGradient(colors: [green, green]);
}

const kSerif = 'SourceSerif';
const kSans = 'PlexSans';
const kMono = 'PlexMono';
const kFont = kSans;

/// Monospace style for registry numbers (OARG/TM/2026/001001).
TextStyle mono({double size = 13, Color? color, FontWeight weight = FontWeight.w400}) =>
    TextStyle(fontFamily: kMono, fontSize: size, color: color, fontWeight: weight, letterSpacing: 0);

/// Thin green · white · blue band used at the top of every page.
class FlagBand extends StatelessWidget {
  final double height;
  const FlagBand({super.key, this.height = 4});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: Row(children: [
          Expanded(child: Container(color: Brand.flagGreen)),
          Expanded(child: Container(color: Colors.white)),
          Expanded(child: Container(color: Brand.flagBlue)),
        ]),
      );
}

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final ink = dark ? const Color(0xFFE6EBF3) : Brand.navy;
  final surface = dark ? const Color(0xFF111826) : Colors.white;
  final line = dark ? const Color(0xFF243048) : Brand.line;
  final scheme = ColorScheme.fromSeed(
    seedColor: Brand.green,
    brightness: b,
    primary: dark ? const Color(0xFF8FB4EC) : Brand.green,
    onPrimary: dark ? const Color(0xFF071530) : Colors.white,
    secondary: dark ? const Color(0xFF6CB2F0) : Brand.blue,
    tertiary: Brand.flagGreen,
    surface: surface,
    onSurface: ink,
    error: Brand.danger,
    outline: line,
  );
  final base = (dark ? ThemeData.dark() : ThemeData.light()).textTheme.apply(fontFamily: kSans, bodyColor: ink, displayColor: ink);
  TextStyle serif(TextStyle? t, double size, {FontWeight w = FontWeight.w600, double ls = -0.3}) =>
      (t ?? const TextStyle()).copyWith(fontFamily: kSerif, fontSize: size, fontWeight: w, letterSpacing: ls, height: 1.15, color: ink);
  final text = base.copyWith(
    displayLarge: serif(base.displayLarge, 56, ls: -1),
    displayMedium: serif(base.displayMedium, 46, ls: -0.8),
    displaySmall: serif(base.displaySmall, 36, ls: -0.6),
    headlineLarge: serif(base.headlineLarge, 32),
    headlineMedium: serif(base.headlineMedium, 28),
    headlineSmall: serif(base.headlineSmall, 22, ls: -0.2),
    titleLarge: base.titleLarge?.copyWith(fontSize: 19, fontWeight: FontWeight.w600, letterSpacing: 0),
    titleMedium: base.titleMedium?.copyWith(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: 0),
    titleSmall: base.titleSmall?.copyWith(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0),
    bodyLarge: base.bodyLarge?.copyWith(fontSize: 16.5, height: 1.55),
    bodyMedium: base.bodyMedium?.copyWith(fontSize: 15, height: 1.5),
    bodySmall: base.bodySmall?.copyWith(fontSize: 13, height: 1.45, color: dark ? const Color(0xFF9AAAA2) : Brand.muted),
    labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.1),
  );
  const r4 = BorderRadius.all(Radius.circular(4));
  const r6 = BorderRadius.all(Radius.circular(6));
  const btnText = TextStyle(fontFamily: kSans, fontWeight: FontWeight.w600, fontSize: 15, letterSpacing: 0.1);
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(borderRadius: r4, borderSide: BorderSide(color: c, width: w));

  return ThemeData(
    useMaterial3: true,
    fontFamily: kSans,
    colorScheme: scheme,
    brightness: b,
    textTheme: text,
    scaffoldBackgroundColor: dark ? const Color(0xFF0A101C) : Brand.paper,
    splashFactory: InkRipple.splashFactory,
    cardTheme: CardThemeData(
      elevation: 0,
      color: surface,
      shape: RoundedRectangleBorder(borderRadius: r6, side: BorderSide(color: line)),
      margin: EdgeInsets.zero,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      border: border(dark ? const Color(0xFF34443C) : const Color(0xFFC3CEC8)),
      enabledBorder: border(dark ? const Color(0xFF34443C) : const Color(0xFFC3CEC8)),
      focusedBorder: border(scheme.primary, 2),
      errorBorder: border(Brand.danger),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      labelStyle: TextStyle(color: dark ? const Color(0xFF9AAAA2) : Brand.muted),
      floatingLabelStyle: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        shape: const RoundedRectangleBorder(borderRadius: r4),
        textStyle: btnText,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        shape: const RoundedRectangleBorder(borderRadius: r4),
        side: BorderSide(color: scheme.primary, width: 1.5),
        foregroundColor: scheme.primary,
        textStyle: btnText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: dark ? const Color(0xFF6CB2F0) : Brand.blue, textStyle: btnText,
          shape: const RoundedRectangleBorder(borderRadius: r4)),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: r4, side: BorderSide(color: line)),
      backgroundColor: surface,
      selectedColor: dark ? const Color(0xFF1B2A47) : Brand.greenTint,
      labelStyle: TextStyle(fontFamily: kSans, color: ink, fontSize: 13.5),
      side: BorderSide(color: line),
      showCheckmark: false,
    ),
    dividerTheme: DividerThemeData(color: line, thickness: 1, space: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: surface,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      shape: Border(bottom: BorderSide(color: line)),
      titleTextStyle: TextStyle(fontFamily: kSerif, fontSize: 20, fontWeight: FontWeight.w600, color: ink),
    ),
    dialogTheme: DialogThemeData(shape: const RoundedRectangleBorder(borderRadius: r6), backgroundColor: surface),
    snackBarTheme: const SnackBarThemeData(shape: RoundedRectangleBorder(borderRadius: r4)),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      indicatorColor: dark ? const Color(0xFF1B2A47) : Brand.greenTint,
      indicatorShape: const RoundedRectangleBorder(borderRadius: r4),
      labelTextStyle: WidgetStatePropertyAll(TextStyle(fontFamily: kSans, fontSize: 12, fontWeight: FontWeight.w600, color: ink)),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: scheme.primary,
      unselectedLabelColor: dark ? const Color(0xFF9AAAA2) : Brand.muted,
      indicatorColor: scheme.primary,
      labelStyle: const TextStyle(fontFamily: kSans, fontWeight: FontWeight.w600, fontSize: 14.5),
      dividerColor: line,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary, linearTrackColor: line),
    checkboxTheme: CheckboxThemeData(shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(3)))),
    listTileTheme: const ListTileThemeData(shape: RoundedRectangleBorder(borderRadius: r4)),
  );
}
