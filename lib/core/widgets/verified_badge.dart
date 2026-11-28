import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';

class VerifiedBadge extends StatelessWidget {
  final double size;
  final bool isVerified;
  final String? username;
  final bool isAdminUser;
  final String? customBadgeText;
  final String? customBadgeColor;
  final String? customBadgeIcon;

  const VerifiedBadge({
    super.key,
    required this.isVerified,
    this.username,
    this.isAdminUser = false,
    this.customBadgeText,
    this.customBadgeColor,
    this.customBadgeIcon,
    this.size = 15,
  });

  IconData? _getIconData(String? iconName) {
    if (iconName == null) return null;
    switch (iconName.toLowerCase()) {
      case 'crown':
        return Icons.emoji_events;
      case 'star':
        return Icons.star;
      case 'shield':
        return Icons.shield;
      case 'fire':
        return Icons.local_fire_department;
      default:
        return null;
    }
  }

  Color _parseColor(String? colorHex, Color defaultColor) {
    if (colorHex == null || colorHex.isEmpty) return defaultColor;
    try {
      final hex = colorHex.replaceFirst('#', '');
      if (hex.length == 6) return Color(int.parse('0xFF$hex'));
      return Color(int.parse('0x$hex'));
    } catch (_) {
      return defaultColor;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isTaezeem = username != null && username!.toLowerCase() == 'taezeem';
    final showVerified = isVerified || isTaezeem;
    final showAdmin = isAdminUser || isTaezeem;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Authentic Instagram Blue Verified Tick
        if (showVerified) ...[
          const SizedBox(width: 4),
          Icon(
            Icons.verified,
            color: AppColors.instagramBlue,
            size: size,
          ),
        ],

        // Owner Badge
        if (isTaezeem) ...[
          const SizedBox(width: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFFD700), Color(0xFFFFA500)],
              ),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.emoji_events, size: (size - 4).clamp(9, 14), color: Colors.black),
                const SizedBox(width: 2),
                Text(
                  'Owner',
                  style: TextStyle(
                    fontSize: (size - 5).clamp(8.5, 12),
                    fontWeight: FontWeight.w800,
                    color: Colors.black,
                  ),
                ),
              ],
            ),
          ),
        ] else if (customBadgeText != null && customBadgeText!.isNotEmpty) ...[
          const SizedBox(width: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
            decoration: BoxDecoration(
              color: _parseColor(customBadgeColor, AppColors.instagramBlue),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (customBadgeIcon != null && _getIconData(customBadgeIcon) != null) ...[
                  Icon(_getIconData(customBadgeIcon), size: (size - 4).clamp(9, 14), color: Colors.white),
                  const SizedBox(width: 2),
                ],
                Text(
                  customBadgeText!,
                  style: TextStyle(
                    fontSize: (size - 5).clamp(8.5, 12),
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ] else if (showAdmin) ...[
          const SizedBox(width: 4),
          Tooltip(
            message: 'Administrator',
            child: Icon(Icons.shield, color: AppColors.instagramBlue, size: size - 1),
          ),
        ],
      ],
    );
  }
}
