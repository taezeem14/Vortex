import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../utils/image_utils.dart';
import '../../app/theme/app_colors.dart';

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
    Widget avatarWidget = Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.secondaryBackground,
        border: Border.all(
          color: isOnline && showOnlineIndicator ? AppColors.primaryAccent : AppColors.borderDivider,
          width: isOnline && showOnlineIndicator ? 2 : 1,
        ),
      ),
      child: ClipOval(
        child: imageUrl != null && imageUrl!.isNotEmpty
            ? ImageUtils.buildUniversalImage(
                imageUrl!,
                fit: BoxFit.cover,
                placeholder: (context, url) => Container(
                  color: AppColors.secondaryBackground,
                  child: Center(
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(AppColors.mutedText),
                      ),
                    ),
                  ),
                ),
                errorWidget: (context, url, error) => Center(
                  child: Icon(
                    PhosphorIcons.user(),
                    color: AppColors.mutedText,
                    size: radius,
                  ),
                ),
              )
            : Center(
                child: Icon(
                  PhosphorIcons.user(),
                  color: AppColors.mutedText,
                  size: radius,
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
      return Stack(
        children: [
          avatarWidget,
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: radius * 0.5,
              height: radius * 0.5,
              decoration: BoxDecoration(
                color: AppColors.primaryAccent,
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.primaryBackground,
                  width: 1.5,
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
