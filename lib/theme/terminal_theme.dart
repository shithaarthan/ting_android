import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class TerminalColors {
  static const Color background = Color(0xFF000000);
  static const Color purple = Color(0xFFd36ce0);
  static const Color text = Color(0xFFE0E0E0); // Off-white for readability
}

ThemeData terminalTheme() {
  return ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: TerminalColors.background,
    primaryColor: TerminalColors.purple,
    colorScheme: const ColorScheme.dark(
      primary: TerminalColors.purple,
      secondary: TerminalColors.purple,
      surface: TerminalColors.background,
      background: TerminalColors.background,
    ),
    textTheme: GoogleFonts.robotoMonoTextTheme(
      ThemeData.dark().textTheme,
    ).apply(
      bodyColor: TerminalColors.text,
      displayColor: TerminalColors.purple,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: TerminalColors.background,
      elevation: 0,
      titleTextStyle: TextStyle(color: TerminalColors.purple, fontSize: 20),
      iconTheme: IconThemeData(color: TerminalColors.purple),
    ),
  );
}
