import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {

  // Added missing constants for compatibility with existing code
  static const Color background = Colors.white;
  static const Color primary = Color(0xFF2E7D32); // Colors.green.shade800
  static const Color paid = Color(0xFF4CAF50); // Green
  static const Color pending = Color(0xFFF44336); // Red
  static const Color cardBg = Color(0xFFF5F5F5); // Colors.grey.shade100

  static ThemeData lightTheme = ThemeData(

    scaffoldBackgroundColor: Colors.white,

    colorScheme: ColorScheme.fromSeed(
      seedColor: Colors.green.shade800,
    ),

    textTheme: GoogleFonts.poppinsTextTheme(),

    appBarTheme: AppBarTheme(
      backgroundColor: Colors.green.shade800,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: true,
    ),

    cardTheme: CardThemeData(
      color: Colors.grey.shade100,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
    ),

    elevatedButtonTheme:
        ElevatedButtonThemeData(

      style: ElevatedButton.styleFrom(
        backgroundColor:
            Colors.green.shade800,

        foregroundColor: Colors.white,

        padding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 14,
        ),

        shape: RoundedRectangleBorder(
          borderRadius:
              BorderRadius.circular(14),
        ),
      ),
    ),
  );
}
