import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../app/theme/app_colors.dart';
import '../utils/image_utils.dart';

/// Clean Instagram circular avatar with subtle hairline edge and green active dot.
class AppAvatar extends StatelessWidget {
  final String? imageUrl;
  final double radius;
  final bool isOnline;
  final bool showOnlineIndicator;
  final VoidCallback? onTap;

  const AppAvatar({
    super.key,
    this.imageUrl,
    this.radius = 24,
    this.isOnline = false,
    this.showOnlineIndicator = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final diameter = radius * 2;
    Widget avatarWidget = Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.elevatedSurface,
        border: Border.all(
          color: AppColors.isDark
              ? Colors.white.withValues(alpha: 0.10)
              : Colors.black.withValues(alpha: 0.08),
          width: 0.5,
        ),
      ),
      child: ClipOval(
        child: imageUrl != null && imageUrl!.isNotEmpty
            ? ImageUtils.buildUniversalImage(
                imageUrl!,
                width: diameter,
                height: diameter,
                fit: BoxFit.cover,
                placeholder: (_, _) => Container(color: AppColors.elevatedSurface),
                errorWidget: (_, _, _) => Center(
                  child: Icon(
                    PhosphorIcons.user(PhosphorIconsStyle.fill),
                    color: AppColors.mutedText,
                    size: radius * 0.95,
                  ),
                ),
              )
            : Center(
                child: Icon(
                  PhosphorIcons.user(PhosphorIconsStyle.fill),
                  color: AppColors.mutedText,
                  size: radius * 0.95,
                ),
              ),
      ),
    );

    if (onTap != null) {
      avatarWidget = GestureDetector(
        onTap: onTap,
        child: avatarWidget,
      );
    }

    if (showOnlineIndicator && isOnline) {
      final dotSize = (radius * 0.52).clamp(11.0, 15.0);
      return Stack(
        clipBehavior: Clip.none,
        children: [
          avatarWidget,
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: dotSize,
              height: dotSize,
              decoration: BoxDecoration(
                color: AppColors.closeFriendsGreen,
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.primaryBackground,
                  width: 2.0,
                ),
              ),
            ),
          ),
        ],
      );
    }

    return avatarWidget;
  }
}
