import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_text_styles.dart';

class AppButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final Color? backgroundColor;
  final Color textColor;
  final Widget? icon;
  final double? width;
  final double height;
  final bool isOutline;

  const AppButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.backgroundColor,
    this.textColor = Colors.white,
    this.icon,
    this.width,
    this.height = 44,
    this.isOutline = false,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedBgColor = backgroundColor ?? AppColors.instagramBlue;
    final ButtonStyle style = isOutline
        ? OutlinedButton.styleFrom(
            foregroundColor: resolvedBgColor,
            side: BorderSide(color: AppColors.borderDivider, width: 1),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
          )
        : ElevatedButton.styleFrom(
            backgroundColor: resolvedBgColor,
            disabledBackgroundColor: resolvedBgColor.withValues(alpha: 0.4),
            foregroundColor: textColor,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
          );

    final Widget childWidget = isLoading
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(
                isOutline ? resolvedBgColor : textColor,
              ),
            ),
          )
        : Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                icon!,
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.smBold.copyWith(
                    fontSize: 14,
                    color: isOutline ? AppColors.primaryText : textColor,
                  ),
                ),
              ),
            ],
          );

    return SizedBox(
      width: width ?? double.infinity,
      height: height,
      child: isOutline
          ? OutlinedButton(
              onPressed: isLoading ? null : onPressed,
              style: style,
              child: childWidget,
            )
          : ElevatedButton(
              onPressed: isLoading ? null : onPressed,
              style: style,
              child: childWidget,
            ),
    );
  }
}
