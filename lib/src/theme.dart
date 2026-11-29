import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// SAP Fiori "Quartz Light" look in Molenstraat's black and white: a black
// shell bar, a light grey page, white cards with small corners, black as
// the accent, and Fiori's semantic colours for statuses.

/// The accent: buttons, links, selected items (Molenstraat black).
const accent = Color(0xFF000000);
const accentDark = Color(0xFF000000);

/// Soft accent background: selected list items, tonal buttons.
const accentSoft = Color(0xFFEBEBEB);

/// The shell bar across the top of the app.
const shellBar = Color(0xFF000000);

/// Text, secondary text, separators, page background (Fiori Quartz Light).
const ink = Color(0xFF32363A);
const muted = Color(0xFF6A6D70);
const line = Color(0xFFE5E5E5);
const canvas = Color(0xFFF7F7F7);

/// Border of input fields.
const fieldBorder = Color(0xFF89919A);

// Fiori semantic colours: text/icon colour and a light background.
const positive = Color(0xFF107E3E);
const positiveSoft = Color(0xFFF1FDF6);
const critical = Color(0xFFE9730C);
const criticalSoft = Color(0xFFFEF7F1);
const negative = Color(0xFFBB0000);
const negativeSoft = Color(0xFFFFEBEB);
const information = Color(0xFF0A6ED1);
const informationSoft = Color(0xFFF5FAFF);
const neutral = Color(0xFF6A6D70);
const neutralSoft = Color(0xFFF4F4F4);

/// Extra Fiori indication colours, for statuses that need their own hue.
const teal = Color(0xFF0F828F);
const tealSoft = Color(0xFFEEF8F9);
const purple = Color(0xFF7C4FB5);
const purpleSoft = Color(0xFFF5F0FB);

const danger = negative;

/// Corner radius of cards, fields, buttons and dialogs.
const corner = 4.0;

ThemeData buildTheme() {
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(corner),
  );
  const buttonText = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    fontFamily: 'Arial',
  );
  const buttonPadding = EdgeInsets.symmetric(horizontal: 16);
  const buttonSize = Size(64, 36);
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: accent,
      primary: accent,
      onPrimary: Colors.white,
      surface: Colors.white,
      error: negative,
    ),
    scaffoldBackgroundColor: canvas,
    // Fiori's own font is "72"; Arial is its standard fallback.
    fontFamily: 'Arial',
    textTheme: const TextTheme(
      bodyMedium: TextStyle(color: ink),
      bodySmall: TextStyle(color: muted),
    ),
    dividerTheme: const DividerThemeData(color: line, space: 1),
    appBarTheme: const AppBarTheme(
      backgroundColor: shellBar,
      foregroundColor: Colors.white,
      surfaceTintColor: shellBar,
      elevation: 0,
      toolbarHeight: 48,
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        fontFamily: 'Arial',
      ),
      systemOverlayStyle: SystemUiOverlayStyle.light,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      // Narrow margins on a phone, so the roomier forms keep wide fields.
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: shape,
      titleTextStyle: const TextStyle(
        color: ink,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        fontFamily: 'Arial',
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: Colors.white,
        minimumSize: buttonSize,
        padding: buttonPadding,
        textStyle: buttonText,
        shape: shape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: accent,
        backgroundColor: Colors.white,
        side: const BorderSide(color: accent),
        minimumSize: buttonSize,
        padding: buttonPadding,
        textStyle: buttonText,
        shape: shape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: accent,
        minimumSize: buttonSize,
        padding: buttonPadding,
        textStyle: buttonText,
        shape: shape,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        foregroundColor: ink,
        selectedForegroundColor: Colors.white,
        selectedBackgroundColor: accent,
        side: const BorderSide(color: fieldBorder),
        shape: shape,
      ),
    ),
    chipTheme: ChipThemeData(
      shape: shape,
      side: const BorderSide(color: line),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.white,
      shape: shape.copyWith(side: const BorderSide(color: line)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: accentSoft,
      indicatorShape: shape,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: accent),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(corner),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
      shape: shape,
    ),
  );
}
