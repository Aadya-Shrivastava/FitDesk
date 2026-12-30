import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

// ----------------------------------------------------------------------------
// APP-WIDE COLOR PALETTE
// The one place to edit colours. Every colour has a dark and a light value;
// main.dart sets [isDark] from the phone and rebuilds the app when it changes.
// The colours are getters, so widgets that use them can't be `const`.
// ----------------------------------------------------------------------------
class AppPalette {
  AppPalette._();

  static bool isDark = true;

  static Color _pick(int dark, int light) => Color(isDark ? dark : light);

  // The same in both themes: buttons are brinjal purple with white text.
  static const primary = Color(0xFF6B21A8);
  static const accent = Color(0xFF4C1D95); // avatars, the expense line
  static const onPrimary = Color(0xFFFFFFFF); // text and icons on primary/accent

  static Color get secondary => _pick(0xFFA78BFA, 0xFF7C3AED); // icons, links, highlights
  static Color get background => _pick(0xFF000000, 0xFFF6F5FA); // page
  static Color get surface => _pick(0xFF241535, 0xFFFFFFFF); // cards, inputs, sheets
  static Color get textPrimary => _pick(0xFFFFFFFF, 0xFF1C1528);
  static Color get textSecondary => _pick(0xFFB8A4E3, 0xFF625A75); // muted/label text
  static Color get textFaint => _pick(0xFF8F7DB8, 0xFF7A728C); // minor hints
  static Color get border => _pick(0xFF3A2150, 0xFFE4E0ED);
  static Color get track => _pick(0x1FFFFFFF, 0xFFE6E0F2); // unfilled part of a progress bar

  // Meaning: green = fine, amber = soon, red = expired, due or destructive.
  static Color get success => _pick(0xFF22C55E, 0xFF15803D);
  static Color get warning => _pick(0xFFF59E0B, 0xFFB45309);
  static Color get error => _pick(0xFFEF4444, 0xFFDC2626);

  // App bars of the older screens: purple in the dark theme, white in the light one.
  static Color get bar => isDark ? primary : surface;
  static Color get onBar => textPrimary;
  static Color get barButton => _pick(0xFFFFFFFF, 0xFFF0E9FE); // "View ..." button in the bar

  /// Soft lift for cards; the dark theme separates them by colour alone.
  static List<BoxShadow> get cardShadow => isDark
      ? const []
      : const [BoxShadow(color: Color(0x0F2E1065), blurRadius: 14, offset: Offset(0, 4))];

  // Header gradient used wherever the gym_header image sits (drawer header,
  // dashboard banner). Dark: ~60% black fading into ~40% purple, so the image's
  // dark-purple background blends into the card. Light: a quiet lavender.
  static LinearGradient get headerGradient => isDark
      ? const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF000000), Color(0xFF12081E), primary],
          stops: [0.0, 0.6, 1.0],
        )
      : const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFFFF), Color(0xFFF5F0FF), Color(0xFFE6DAFD)],
          stops: [0.0, 0.5, 1.0],
        );

  /// Status bar icons that stay readable on the page.
  static SystemUiOverlayStyle get overlayStyle =>
      (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent);

  static ThemeData get theme {
    final brightness = isDark ? Brightness.dark : Brightness.light;
    OutlineInputBorder outline(Color color, [double width = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );
    return ThemeData(
      brightness: brightness,
      useMaterial3: true,
      scaffoldBackgroundColor: background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: brightness,
        primary: primary,
        secondary: secondary,
        surface: surface,
        onPrimary: onPrimary,
        onSurface: textPrimary,
        error: error,
      ),
      cardColor: surface,
      // Null keeps the look the dark theme always had.
      cardTheme: isDark ? null : CardThemeData(color: surface, surfaceTintColor: surface),
      drawerTheme: isDark ? null : DrawerThemeData(backgroundColor: surface),
      dialogTheme: isDark ? null : DialogThemeData(backgroundColor: surface),
      bottomSheetTheme: isDark ? null : BottomSheetThemeData(backgroundColor: surface),
      popupMenuTheme: isDark ? null : PopupMenuThemeData(color: surface),
      dividerColor: border,
      iconTheme: IconThemeData(color: textPrimary),
      appBarTheme: AppBarTheme(
        backgroundColor: bar,
        foregroundColor: onBar,
        elevation: 0,
        centerTitle: true,
        scrolledUnderElevation: isDark ? null : 0,
        shape: isDark ? null : Border(bottom: BorderSide(color: border)),
        systemOverlayStyle: isDark ? null : overlayStyle,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        hintStyle: TextStyle(color: textSecondary),
        labelStyle: TextStyle(color: textSecondary),
        border: outline(border),
        enabledBorder: outline(border),
        focusedBorder: outline(secondary, 1.5),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          elevation: isDark ? null : 0,
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: onPrimary,
      ),
      // Rounded sans-serif app-wide, also for Material widgets that don't set
      // their own GoogleFonts style (buttons, dialogs, etc.).
      textTheme: GoogleFonts.poppinsTextTheme(ThemeData(brightness: brightness).textTheme),
      fontFamily: GoogleFonts.poppins().fontFamily,
    );
  }
}
