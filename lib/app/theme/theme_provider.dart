import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'app_colors.dart';

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(() {
  return ThemeModeNotifier();
});

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    bool isDark = true;
    try {
      if (Hive.isBoxOpen('settings')) {
        isDark = Hive.box('settings').get('isDark', defaultValue: true) == true;
      }
    } catch (_) {
      isDark = true;
    }
    AppColors.setDarkMode(isDark);
    return isDark ? ThemeMode.dark : ThemeMode.light;
  }

  void toggleTheme() {
    final nextIsDark = state != ThemeMode.dark;
    AppColors.setDarkMode(nextIsDark);
    try {
      if (Hive.isBoxOpen('settings')) {
        Hive.box('settings').put('isDark', nextIsDark);
      }
    } catch (_) {}
    state = nextIsDark ? ThemeMode.dark : ThemeMode.light;
  }
}
