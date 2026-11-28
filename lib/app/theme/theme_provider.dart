import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(() {
  return ThemeModeNotifier();
});

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    try {
      final box = Hive.box('settings');
      final isDark = box.get('isDark', defaultValue: true);
      return isDark ? ThemeMode.dark : ThemeMode.light;
    } catch (_) {
      return ThemeMode.dark;
    }
  }

  void toggleTheme() {
    final isDark = state == ThemeMode.dark;
    final next = isDark ? ThemeMode.light : ThemeMode.dark;
    try {
      final box = Hive.box('settings');
      box.put('isDark', !isDark);
    } catch (_) {}
    state = next;
  }
}
