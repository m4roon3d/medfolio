import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Pharmacy-label palette: emerald field, pink flags, black ink.
class Bw extends ThemeExtension<Bw> {
  final Color field, fieldInk, pink, pinkSoft, bad, ok, panel, line, soft, mute, card;
  const Bw({
    required this.field,
    required this.fieldInk,
    required this.pink,
    required this.pinkSoft,
    required this.bad,
    required this.ok,
    required this.panel,
    required this.line,
    required this.soft,
    required this.mute,
    required this.card,
  });

  static const light = Bw(
    field: Color(0xFF00A86B),
    fieldInk: Color(0xFF03130C),
    pink: Color(0xFFFFD6E0),
    pinkSoft: Color(0xFFFFE9EF),
    bad: Color(0xFFC4123B),
    ok: Color(0xFF00804F),
    panel: Color(0xFFF3F6F4),
    line: Color(0xFF0B0B0B),
    soft: Color(0x1A0B0B0B),
    mute: Color(0xFF545A57),
    card: Colors.white,
  );
  static const dark = Bw(
    field: Color(0xFF0A4A31),
    fieldInk: Color(0xFFEAFFF4),
    pink: Color(0xFF4A1A28),
    pinkSoft: Color(0xFF2A1018),
    bad: Color(0xFFFF7D97),
    ok: Color(0xFF3DDC97),
    panel: Color(0xFF0A2018),
    line: Color(0xFFCFE9DB),
    soft: Color(0x1FFFFFFF),
    mute: Color(0xFF9FB8AB),
    card: Color(0xFF071A12),
  );

  @override
  Bw copyWith() => this;
  @override
  Bw lerp(ThemeExtension<Bw>? other, double t) => t < .5 ? this : (other as Bw? ?? this);
}

extension BwX on BuildContext {
  Bw get bw => Theme.of(this).extension<Bw>()!;
  ColorScheme get cs => Theme.of(this).colorScheme;
  TextTheme get tt => Theme.of(this).textTheme;
}

TextTheme _font(TextTheme base) {
  try {
    return GoogleFonts.getTextTheme('Schibsted Grotesk', base);
  } catch (_) {
    return base;
  }
}

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final bw = dark ? Bw.dark : Bw.light;
  final bg = dark ? const Color(0xFF04140D) : Colors.white;
  final ink = dark ? const Color(0xFFE8F6EE) : const Color(0xFF0B0B0B);
  final cs = ColorScheme(
    brightness: b,
    primary: ink,
    onPrimary: bg,
    secondary: bw.field,
    onSecondary: bw.fieldInk,
    error: bw.bad,
    onError: Colors.white,
    surface: bg,
    onSurface: ink,
    surfaceContainerHighest: bw.panel,
    outline: bw.line,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: cs, brightness: b);
  final text = _font(base.textTheme).apply(bodyColor: ink, displayColor: ink);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(999));
  return base.copyWith(
    scaffoldBackgroundColor: bg,
    textTheme: text.copyWith(
      headlineLarge: text.headlineLarge?.copyWith(fontWeight: FontWeight.w800, height: 1.05, letterSpacing: -0.5),
      headlineMedium: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800, height: 1.08),
      headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800, height: 1.1),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    ),
    extensions: [bw],
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      shape: Border(bottom: BorderSide(color: bw.line, width: 2)),
      titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ink,
        foregroundColor: bg,
        minimumSize: const Size(44, 46),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: shape,
        textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size(44, 46),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        side: BorderSide(color: bw.line, width: 2),
        shape: shape,
        textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: bg,
      indicatorColor: ink,
      surfaceTintColor: Colors.transparent,
      height: 68,
      iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? bg : bw.mute)),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => text.labelSmall?.copyWith(
          fontWeight: FontWeight.w700, color: s.contains(WidgetState.selected) ? ink : bw.mute)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: bw.line, width: 2)),
      enabledBorder:
          OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: bw.line, width: 2)),
      focusedBorder:
          OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: bw.bad, width: 2)),
    ),
    dividerTheme: DividerThemeData(color: bw.soft, thickness: 1, space: 1),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: ink),
    chipTheme: base.chipTheme.copyWith(
      side: BorderSide(color: bw.line, width: 2),
      shape: shape,
      labelStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    ),
  );
}
