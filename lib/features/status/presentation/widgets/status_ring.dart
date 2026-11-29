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
  final bool keepSpaceWhenEmpty;

  const StatusRing({
    super.key,
    required this.child,
    this.hasUnseen = true,
    this.hasStory = true,
    this.isCloseFriends = false,
    this.segmentsCount = 1,
    this.strokeWidth = 2.4,
    this.padding = 2.2,
    this.keepSpaceWhenEmpty = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!hasStory) {
      if (!keepSpaceWhenEmpty) return child;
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

    final effectiveStroke = hasUnseen ? strokeWidth : 1.2;
    final extraOuterPad = hasUnseen ? 0.0 : (strokeWidth - 1.2).clamp(0.0, 4.0);

    return Padding(
      padding: EdgeInsets.all(extraOuterPad),
      child: Container(
        padding: EdgeInsets.all(effectiveStroke),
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
      ),
    );
  }
}
