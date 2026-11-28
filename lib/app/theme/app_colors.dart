import 'package:flutter/material.dart';
import 'package:hive/hive.dart';

class AppColors {
  static bool? _isDarkOverride;

  static void setDarkMode(bool isDark) {
    _isDarkOverride = isDark;
  }

  static bool get isDark {
    if (_isDarkOverride != null) return _isDarkOverride!;
    try {
      return Hive.box('settings').get('isDark', defaultValue: true);
    } catch (_) {
      return true;
    }
  }

  // Authentic Instagram OLED Dark & Crisp Light Palette
  static Color get primaryBackground => isDark ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
  static Color get secondaryBackground => isDark ? const Color(0xFF121212) : const Color(0xFFFAFAFA);
  static Color get surfaceContainer => isDark ? const Color(0xFF1A1A1A) : const Color(0xFFFFFFFF);
  static Color get elevatedSurface => isDark ? const Color(0xFF262626) : const Color(0xFFEFEFEF);
  static Color get borderDivider => isDark ? const Color(0xFF262626) : const Color(0xFFDBDBDB);
  static Color get hairlineBorder => borderDivider;

  // Text Colors
  static Color get primaryText => isDark ? const Color(0xFFF5F5F5) : const Color(0xFF000000);
  static Color get secondaryText => mutedText;
  static Color get secondaryAccent => primaryText;
  static Color get mutedText => isDark ? const Color(0xFFA8A8A8) : const Color(0xFF737373);

  // Instagram Brand Accents
  static Color get primaryAccent => const Color(0xFF0095F6); // Official Instagram Blue
  static const Color instagramBlue = Color(0xFF0095F6);
  static const Color instagramLikeRed = Color(0xFFFF3040);
  static const Color closeFriendsGreen = Color(0xFF1CD14F);
  static const Color activeOnlineGreen = Color(0xFF25D366);
  static Color get destructive => const Color(0xFFED4956);

  // Feature Accents
  static const Color sonicCyan = Color(0xFF38BDF8);
  static const Color goldCrown = Color(0xFFFFD700);
  static const Color neonPurple = Color(0xFF833AB4);

  // Iconic Instagram Gradients
  static const List<Color> storyGradientColors = [
    Color(0xFFFEDA75),
    Color(0xFFFA7E1E),
    Color(0xFFD62976),
    Color(0xFF962FBF),
    Color(0xFF4F5BD5),
  ];

  static const LinearGradient instagramStoryGradient = LinearGradient(
    colors: storyGradientColors,
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
  );

  static const LinearGradient closeFriendsGradient = LinearGradient(
    colors: [Color(0xFF1CD14F), Color(0xFF00B84C)],
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
  );

  // Instagram DM Chat Bubbles & Themes
  static Color get sentBubble => const Color(0xFF3797F0);
  static Color get receivedBubble => isDark ? const Color(0xFF262626) : const Color(0xFFEFEFEF);

  static const Map<String, List<Color>> dmChatThemes = {
    'default': [Color(0xFF7B2FF7), Color(0xFF3797F0)],
    'love': [Color(0xFFFF2A85), Color(0xFFFF6B9D)],
    'sunset': [Color(0xFFFD1D1D), Color(0xFFFCB045)],
    'ocean': [Color(0xFF0072FF), Color(0xFF00C6FF)],
    'berry': [Color(0xFF833AB4), Color(0xFFE1306C)],
    'monochrome': [Color(0xFF3A3A3A), Color(0xFF1F1F1F)],
  };

  static LinearGradient getDmThemeGradient(String? themeKey) {
    final colors = dmChatThemes[themeKey] ?? dmChatThemes['default']!;
    return LinearGradient(
      colors: colors,
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
  }
}
