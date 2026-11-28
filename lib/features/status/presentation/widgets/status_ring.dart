import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';

/// Iconic Instagram Gradient Story Ring (supports standard rainbow gradient,
/// Close Friends bright green ring, and muted seen ring).
class StatusRing extends StatelessWidget {
  final Widget child;
  final bool hasUnseen;
  final bool hasStory;
  final bool isCloseFriends;
  final int segmentsCount;
  final double strokeWidth;
  final double padding;

  const StatusRing({
    super.key,
    required this.child,
    this.hasUnseen = true,
    this.hasStory = true,
    this.isCloseFriends = false,
    this.segmentsCount = 1,
    this.strokeWidth = 2.6,
    this.padding = 2.5,
  });

  @override
  Widget build(BuildContext context) {
    if (!hasStory) {
      return Padding(
        padding: EdgeInsets.all(padding + strokeWidth),
        child: child,
      );
    }

    final Gradient? ringGradient = hasUnseen
        ? (isCloseFriends
            ? AppColors.closeFriendsGradient
            : AppColors.instagramStoryGradient)
        : null;

    return Container(
      padding: EdgeInsets.all(strokeWidth),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: ringGradient,
        color: ringGradient == null ? AppColors.borderDivider : null,
      ),
      child: Container(
        padding: EdgeInsets.all(padding),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.primaryBackground,
        ),
        child: child,
      ),
    );
  }
}
