import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_colors.dart';
import 'app_text_styles.dart';

class AppTheme {
  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      primaryColor: AppColors.instagramBlue,
      scaffoldBackgroundColor: const Color(0xFF000000),
      cardColor: const Color(0xFF121212),
      dividerColor: const Color(0xFF262626),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF000000),
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFF0095F6),
        secondary: Color(0xFFF5F5F5),
        surface: Color(0xFF121212),
        error: Color(0xFFED4956),
        onPrimary: Colors.white,
        onSecondary: Colors.black,
        onSurface: Color(0xFFF5F5F5),
        onError: Colors.white,
      ),
      textTheme: TextTheme(
        bodyLarge: AppTextStyles.baseRegular.copyWith(color: const Color(0xFFF5F5F5)),
        bodyMedium: AppTextStyles.smRegular.copyWith(color: const Color(0xFFF5F5F5)),
        titleLarge: AppTextStyles.lgBold.copyWith(color: const Color(0xFFF5F5F5)),
        titleMedium: AppTextStyles.mdBold.copyWith(color: const Color(0xFFF5F5F5)),
        titleSmall: AppTextStyles.smBold.copyWith(color: const Color(0xFFF5F5F5)),
        labelLarge: AppTextStyles.baseBold.copyWith(color: const Color(0xFFF5F5F5)),
        labelSmall: AppTextStyles.xsRegular.copyWith(color: const Color(0xFFA8A8A8)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF262626),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF363636), width: 0.7),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF0095F6), width: 1.2),
        ),
        labelStyle: const TextStyle(color: Color(0xFFA8A8A8), fontSize: 13),
        hintStyle: const TextStyle(color: Color(0xFFA8A8A8), fontSize: 13),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF0095F6),
          foregroundColor: Colors.white,
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Color(0xFF000000),
        selectedItemColor: Colors.white,
        unselectedItemColor: Color(0xFFF5F5F5),
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      dialogTheme: const DialogThemeData(backgroundColor: Color(0xFF262626)),
    );
  }

  static ThemeData get lightTheme {
    return ThemeData(
      brightness: Brightness.light,
      primaryColor: AppColors.instagramBlue,
      scaffoldBackgroundColor: const Color(0xFFFFFFFF),
      cardColor: const Color(0xFFFFFFFF),
      dividerColor: const Color(0xFFDBDBDB),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFFFFFFF),
        foregroundColor: Colors.black,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
      ),
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF0095F6),
        secondary: Color(0xFF000000),
        surface: Color(0xFFFFFFFF),
        error: Color(0xFFED4956),
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: Color(0xFF000000),
        onError: Colors.white,
      ),
      textTheme: TextTheme(
        bodyLarge: AppTextStyles.baseRegular.copyWith(color: Colors.black),
        bodyMedium: AppTextStyles.smRegular.copyWith(color: Colors.black),
        titleLarge: AppTextStyles.lgBold.copyWith(color: Colors.black),
        titleMedium: AppTextStyles.mdBold.copyWith(color: Colors.black),
        titleSmall: AppTextStyles.smBold.copyWith(color: Colors.black),
        labelLarge: AppTextStyles.baseBold.copyWith(color: Colors.black),
        labelSmall: AppTextStyles.xsRegular.copyWith(color: const Color(0xFF737373)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFEFEFEF),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFDBDBDB), width: 0.7),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF0095F6), width: 1.2),
        ),
        labelStyle: const TextStyle(color: Color(0xFF737373), fontSize: 13),
        hintStyle: const TextStyle(color: Color(0xFF737373), fontSize: 13),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF0095F6),
          foregroundColor: Colors.white,
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Color(0xFFFFFFFF),
        selectedItemColor: Colors.black,
        unselectedItemColor: Colors.black87,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      dialogTheme: const DialogThemeData(backgroundColor: Color(0xFFFFFFFF)),
    );
  }
}
