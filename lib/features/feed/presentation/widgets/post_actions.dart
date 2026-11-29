import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';

/// Authentic Instagram Post Action Bar:
/// Left: Heart, Comment, Share Paper Plane
/// Center: Carousel dot indicators (when mediaCount > 1) — non-overlapping 3-zone layout!
/// Right: Bookmark ribbon
class PostActions extends StatefulWidget {
  final bool isLiked;
  final int likesCount;
  final int commentsCount;
  final VoidCallback onLikeTap;
  final VoidCallback onCommentTap;
  final VoidCallback onShareTap;
  final bool isBookmarked;
  final VoidCallback onBookmarkTap;
  final int carouselCount;
  final int carouselIndex;
  final bool commentsDisabled;

  const PostActions({
    super.key,
    required this.isLiked,
    required this.likesCount,
    required this.commentsCount,
    required this.onLikeTap,
    required this.onCommentTap,
    required this.onShareTap,
    this.isBookmarked = false,
    required this.onBookmarkTap,
    this.carouselCount = 1,
    this.carouselIndex = 0,
    this.commentsDisabled = false,
  });

  @override
  State<PostActions> createState() => _PostActionsState();
}

class _PostActionsState extends State<PostActions> with TickerProviderStateMixin {
  late final AnimationController _likeAnimController;
  late final Animation<double> _likeScaleAnim;
  late final AnimationController _bookmarkAnimController;
  late final Animation<double> _bookmarkScaleAnim;

  @override
  void initState() {
    super.initState();
    _likeAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _likeScaleAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.30), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.30, end: 1.0), weight: 50),
    ]).animate(CurvedAnimation(parent: _likeAnimController, curve: Curves.easeOut));

    _bookmarkAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _bookmarkScaleAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.25), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.25, end: 1.0), weight: 50),
    ]).animate(CurvedAnimation(parent: _bookmarkAnimController, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _likeAnimController.dispose();
    _bookmarkAnimController.dispose();
    super.dispose();
  }

  void _triggerLike() {
    HapticFeedback.lightImpact();
    _likeAnimController.forward(from: 0.0);
    widget.onLikeTap();
  }

  void _triggerBookmark() {
    HapticFeedback.lightImpact();
    _bookmarkAnimController.forward(from: 0.0);
    widget.onBookmarkTap();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: Row(
        children: [
          // Left Action Cluster
          Expanded(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: _triggerLike,
                  behavior: HitTestBehavior.opaque,
                  child: ScaleTransition(
                    scale: _likeScaleAnim,
                    child: Icon(
                      widget.isLiked
                          ? PhosphorIcons.heart(PhosphorIconsStyle.fill)
                          : PhosphorIcons.heart(),
                      color: widget.isLiked ? AppColors.instagramLikeRed : AppColors.primaryText,
                      size: 25,
                    ),
                  ),
                ),
                if (!widget.commentsDisabled) ...[
                  const SizedBox(width: 15),
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      widget.onCommentTap();
                    },
                    behavior: HitTestBehavior.opaque,
                    child: Icon(
                      PhosphorIcons.chatCircle(),
                      color: AppColors.primaryText,
                      size: 24,
                    ),
                  ),
                ],
                const SizedBox(width: 15),
                GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    widget.onShareTap();
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Icon(
                    PhosphorIcons.paperPlaneTilt(),
                    color: AppColors.primaryText,
                    size: 24,
                  ),
                ),
              ],
            ),
          ),

          // Center Carousel Dots (non-overlapping)
          if (widget.carouselCount > 1)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(widget.carouselCount.clamp(0, 7), (index) {
                final active = index == widget.carouselIndex.clamp(0, 6);
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: active ? 6.0 : 5.0,
                  height: active ? 6.0 : 5.0,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: active
                        ? AppColors.instagramBlue
                        : AppColors.mutedText.withValues(alpha: 0.4),
                  ),
                );
              }),
            ),

          // Right Bookmark Cluster
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onTap: _triggerBookmark,
                behavior: HitTestBehavior.opaque,
                child: ScaleTransition(
                  scale: _bookmarkScaleAnim,
                  child: Icon(
                    widget.isBookmarked
                        ? PhosphorIcons.bookmarkSimple(PhosphorIconsStyle.fill)
                        : PhosphorIcons.bookmarkSimple(),
                    color: AppColors.primaryText,
                    size: 24,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
