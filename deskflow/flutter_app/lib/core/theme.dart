import 'package:flutter/material.dart';

class AppTheme {
  static const Color primary = Color(0xFF4353D8);
  static const Color primaryDark = Color(0xFF303FAF);
  static const Color background = Color(0xFFF5F7FB);
  static const Color surface = Colors.white;
  static const Color success = Color(0xFF159B72);
  static const Color warning = Color(0xFFD99018);
  static const Color danger = Color(0xFFD94B55);
  static const Color textPrimary = Color(0xFF182230);
  static const Color textSecondary = Color(0xFF667085);
  static const Color border = Color(0xFFE4E8F0);

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF101522) : background;
    final card = isDark ? const Color(0xFF192233) : surface;
    final fg = isDark ? const Color(0xFFE9EDF5) : textPrimary;
    final muted = isDark ? const Color(0xFF9AA7BB) : textSecondary;
    final line = isDark ? const Color(0xFF2B374A) : border;
    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      primary: primary,
      surface: card,
      error: danger,
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        backgroundColor: card,
        foregroundColor: fg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: card,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: line),
        ),
      ),
      dividerTheme: DividerThemeData(color: line),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: TextStyle(color: fg, fontSize: 14),
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(card),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: isDark ? const Color(0xFFB5C0D2) : textSecondary,
        textColor: fg,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF202C3E) : const Color(0xFFF8F9FC),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primary, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(44, 46),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(44, 44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      textTheme: TextTheme(
        headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: fg),
        titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: fg),
        titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fg),
        bodyLarge: TextStyle(fontSize: 15, color: fg),
        bodyMedium: TextStyle(fontSize: 14, color: fg),
        bodySmall: TextStyle(fontSize: 12, color: muted),
      ),
    );
  }
}
