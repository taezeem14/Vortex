import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/image_utils.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/verified_badge.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../music/presentation/widgets/audio_lyrics_sheet.dart';
import '../../../music/services/audio_preview_manager.dart';
import '../../../profile/providers/user_providers.dart';
import '../../../status/presentation/widgets/status_ring.dart';
import '../../../status/providers/status_providers.dart';
import '../../models/post_model.dart';
import '../../providers/feed_provider.dart';
import '../../providers/feed_providers.dart';
import 'burst_heart_animation.dart';
import 'comments_sheet.dart';
import 'full_screen_image_viewer.dart';
import 'post_actions.dart';
import 'share_post_sheet.dart';

/// Authentic Instagram Feed Post Card with Story ring on avatar, Sine Music audio & lyrics,
/// edge-to-edge carousel with '1/N' pill, double-tap heart, likes row, and hashtag highlights.
class PostCard extends ConsumerStatefulWidget {
  final PostModel post;

  const PostCard({super.key, required this.post});

  @override
  ConsumerState<PostCard> createState() => _PostCardState();
}

class _PostCardState extends ConsumerState<PostCard> {
  final AudioPreviewManager _audio = AudioPreviewManager.instance;
  bool _showHeartOverlay = false;
  int _heartBurstCounter = 0;
  int _currentCarouselIndex = 0;
  bool _isCaptionExpanded = false;
  bool? _isLikedOptimistic;
  int? _likesCountOptimistic;

  String get _audioCtxId => 'post_card_${widget.post.postId}';

  @override
  void initState() {
    super.initState();
    _audio.addListener(_onAudioChanged);
  }

  @override
  void dispose() {
    _audio.removeListener(_onAudioChanged);
    if (_audio.activeContextId == _audioCtxId) {
      _audio.stop();
    }
    super.dispose();
  }

  void _onAudioChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(PostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.post.postId != oldWidget.post.postId) {
      _currentCarouselIndex = 0;
      _isCaptionExpanded = false;
      _showHeartOverlay = false;
      _isLikedOptimistic = null;
      _likesCountOptimistic = null;
    } else if (widget.post.likesCount != oldWidget.post.likesCount ||
        widget.post.likes.length != oldWidget.post.likes.length) {
      _isLikedOptimistic = null;
      _likesCountOptimistic = null;
    }
  }

  void _handleDoubleTapLike(String currentUid) {
    final currentlyLiked = _isLikedOptimistic ?? widget.post.likes.contains(currentUid);
    if (!currentlyLiked) {
      _toggleLikeOptimistic(currentUid);
    }
    setState(() {
      _heartBurstCounter++;
      _showHeartOverlay = true;
    });
  }

  void _toggleLikeOptimistic(String currentUid) async {
    final prevLiked = _isLikedOptimistic ?? widget.post.likes.contains(currentUid);
    final prevCount = _likesCountOptimistic ?? widget.post.likesCount;

    setState(() {
      _isLikedOptimistic = !prevLiked;
      _likesCountOptimistic = _isLikedOptimistic! ? prevCount + 1 : prevCount - 1;
    });

    try {
      await ref.read(postRepositoryProvider).toggleLikePost(widget.post.postId, currentUid);
      ref
          .read(recommendedFeedStateProvider.notifier)
          .updatePostLike(widget.post.postId, currentUid, !prevLiked);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLikedOptimistic = prevLiked;
          _likesCountOptimistic = prevCount;
        });
        context.showSnackBar('Failed to update like: $e', isError: true);
      }
    }
  }

  void _showComments(BuildContext context) {
    if (widget.post.commentsDisabled) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CommentsSheet(postId: widget.post.postId),
    );
  }

  void _sharePost(BuildContext context, String authorUsername) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SharePostSheet(
        mediaURL: widget.post.mediaURLs.isNotEmpty ? widget.post.mediaURLs.first : null,
        caption: widget.post.caption,
        authorUsername: authorUsername,
        mediaType: widget.post.mediaURLs.isNotEmpty ? 'image' : 'text',
        shareTextPrefix: 'Shared a post by @$authorUsername',
      ),
    );
  }

  void _openMusicSheet() {
    final song = widget.post.toSong();
    if (song == null) return;
    AudioLyricsSheet.show(
      context,
      song: song,
      clipStartMs: widget.post.clipStartMs,
    );
  }

  void _toggleInlineAudio() {
    final song = widget.post.toSong();
    if (song == null) return;
    _audio.playSong(
      song,
      contextId: _audioCtxId,
      clipStartMs: widget.post.clipStartMs,
      clipDurationMs: 30000,
    );
  }

  void _showPostOptions(BuildContext context, String currentUid, bool isBookmarked) {
    final currentUserDoc = ref.read(currentUserDocProvider).value;
    final isAdmin = currentUserDoc != null &&
        (currentUserDoc.username.toLowerCase() == 'taezeem' || currentUserDoc.isAdmin);
    final isMe = widget.post.authorId == currentUid;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.secondaryBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderDivider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              ListTile(
                leading: Icon(
                  isBookmarked
                      ? PhosphorIcons.bookmarkSimple(PhosphorIconsStyle.fill)
                      : PhosphorIcons.bookmarkSimple(),
                  color: AppColors.primaryText,
                ),
                title: Text(isBookmarked ? 'Unsave' : 'Save', style: AppTextStyles.baseRegular),
                onTap: () {
                  Navigator.pop(sheetContext);
                  ref.read(postRepositoryProvider).toggleBookmarkPost(currentUid, widget.post.postId);
                },
              ),
              if (widget.post.hasMusic)
                ListTile(
                  leading: Icon(PhosphorIcons.musicNotes(), color: AppColors.primaryText),
                  title: Text('Audio & Synced Lyrics', style: AppTextStyles.baseRegular),
                  subtitle: Text(
                    '${widget.post.audioTrack} • ${widget.post.audioArtist ?? ''}',
                    style: AppTextStyles.xsRegular,
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openMusicSheet();
                  },
                ),
              ListTile(
                leading: Icon(PhosphorIcons.paperPlaneTilt(), color: AppColors.primaryText),
                title: Text('Share to...', style: AppTextStyles.baseRegular),
                onTap: () {
                  Navigator.pop(sheetContext);
                  final author = ref.read(userProfileStreamProvider(widget.post.authorId)).value;
                  if (mounted) _sharePost(this.context, author?.username ?? 'user');
                },
              ),
              if (isMe || isAdmin)
                ListTile(
                  leading: Icon(PhosphorIcons.trash(), color: AppColors.destructive),
                  title: Text(
                    'Delete',
                    style: AppTextStyles.baseBold.copyWith(color: AppColors.destructive),
                  ),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    if (!mounted) return;
                    final confirm = await showDialog<bool>(
                      context: this.context,
                      builder: (dialogContext) => AlertDialog(
                        backgroundColor: AppColors.elevatedSurface,
                        title: Text('Delete post?', style: AppTextStyles.mdBold),
                        content: Text(
                          'This post will be permanently deleted.',
                          style: AppTextStyles.smMuted,
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialogContext, false),
                            child: Text('Cancel', style: TextStyle(color: AppColors.primaryText)),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(dialogContext, true),
                            child: Text('Delete', style: TextStyle(color: AppColors.destructive)),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      try {
                        await ref
                            .read(postRepositoryProvider)
                            .deletePost(widget.post.postId, widget.post.authorId);
                        ref
                            .read(recommendedFeedStateProvider.notifier)
                            .removePost(widget.post.postId);
                        if (!mounted) return;
                        this.context.showSnackBar('Post deleted');
                      } catch (e) {
                        if (!mounted) return;
                        this.context.showSnackBar('Failed to delete post: $e', isError: true);
                      }
                    }
                  },
                ),
              if (!isMe)
                ListTile(
                  leading: Icon(PhosphorIcons.warningOctagon(), color: AppColors.destructive),
                  title: Text('Report', style: TextStyle(color: AppColors.destructive)),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    if (mounted) this.context.showSnackBar('Thanks for letting us know.');
                  },
                ),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }

  List<TextSpan> _buildStyledCaptionSpans(String caption) {
    final spans = <TextSpan>[];
    final words = caption.split(' ');
    final tagColor = AppColors.isDark ? const Color(0xFFE0F1FF) : const Color(0xFF00376B);
    for (int i = 0; i < words.length; i++) {
      final word = words[i];
      final suffix = i < words.length - 1 ? ' ' : '';
      final isTagOrMention = word.startsWith('#') || word.startsWith('@');
      spans.add(
        TextSpan(
          text: '$word$suffix',
          style: AppTextStyles.smRegular.copyWith(
            color: isTagOrMention ? tagColor : AppColors.primaryText,
            fontWeight: isTagOrMention ? FontWeight.w500 : FontWeight.w400,
          ),
        ),
      );
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(authStateProvider).value;
    if (currentUser == null) return const SizedBox.shrink();

    final authorAsync = ref.watch(userProfileStreamProvider(widget.post.authorId));
    final authorStatuses = ref.watch(userStatusesProvider(widget.post.authorId)).value ?? [];
    final hasAuthorStory = authorStatuses.isNotEmpty;
    final hasUnseenStory = authorStatuses.any((s) => !s.viewers.contains(currentUser.uid));

    final isLiked = _isLikedOptimistic ?? widget.post.likes.contains(currentUser.uid);
    final likesCount = _likesCountOptimistic ?? widget.post.likesCount;
    final bookmarkedIdsAsync = ref.watch(userBookmarksProvider(currentUser.uid));
    final isBookmarked = bookmarkedIdsAsync.value?.contains(widget.post.postId) ?? false;

    final isPlayingAudio = _audio.isPlayingContext(_audioCtxId);
    final isLoadingAudio = _audio.isLoadingContext(_audioCtxId);

    return Container(
      color: AppColors.primaryBackground,
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Authentic Instagram Post Header (flush 12px horizontal alignment)
          authorAsync.when(
            data: (author) {
              if (author == null) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        if (hasAuthorStory) {
                          context.push('/status/${author.uid}');
                        } else {
                          context.push('/profile/${author.uid}');
                        }
                      },
                      child: StatusRing(
                        hasStory: hasAuthorStory,
                        hasUnseen: hasUnseenStory,
                        strokeWidth: 1.8,
                        padding: 1.6,
                        child: AppAvatar(imageUrl: author.photoURL, radius: 16),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            onTap: () => context.push('/profile/${author.uid}'),
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    author.username,
                                    style: AppTextStyles.smBold.copyWith(fontSize: 13.5, height: 1.15),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                VerifiedBadge(
                                  isVerified: author.isVerified,
                                  username: author.username,
                                  isAdminUser: author.isAdmin,
                                  customBadgeText: author.customBadgeText,
                                  customBadgeColor: author.customBadgeColor,
                                  customBadgeIcon: author.customBadgeIcon,
                                  size: 13.5,
                                ),
                              ],
                            ),
                          ),
                          if (widget.post.hasMusic)
                            GestureDetector(
                              onTap: _openMusicSheet,
                              child: Padding(
                                padding: const EdgeInsets.only(top: 1.5),
                                child: Row(
                                  children: [
                                    Icon(Icons.music_note_rounded, size: 12, color: AppColors.primaryText),
                                    const SizedBox(width: 3),
                                    Expanded(
                                      child: Text(
                                        '${widget.post.audioTrack}${widget.post.audioArtist != null && widget.post.audioArtist!.isNotEmpty ? ' • ${widget.post.audioArtist}' : ''}',
                                        style: AppTextStyles.xsRegular.copyWith(
                                          color: AppColors.primaryText,
                                          fontSize: 11.5,
                                          height: 1.15,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else if (widget.post.location != null && widget.post.location!.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 1.5),
                              child: Text(
                                widget.post.location!,
                                style: AppTextStyles.xsRegular.copyWith(
                                  color: AppColors.primaryText,
                                  fontSize: 11.5,
                                  height: 1.15,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        PhosphorIcons.dotsThree(PhosphorIconsStyle.bold),
                        color: AppColors.primaryText,
                        size: 21,
                      ),
                      onPressed: () => _showPostOptions(context, currentUser.uid, isBookmarked),
                    ),
                  ],
                ),
              );
            },
            loading: () => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  CircleAvatar(radius: 16, backgroundColor: AppColors.elevatedSurface),
                  const SizedBox(width: 10),
                  Container(width: 100, height: 12, color: AppColors.elevatedSurface),
                ],
              ),
            ),
            error: (_, _) => const SizedBox.shrink(),
          ),

          // Edge-to-Edge Media / Carousel
          GestureDetector(
            onDoubleTap: () => _handleDoubleTapLike(currentUser.uid),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (widget.post.mediaURLs.isEmpty && widget.post.hasMusic)
                  Container(
                    height: 120,
                    width: double.infinity,
                    color: AppColors.secondaryBackground,
                    alignment: Alignment.center,
                    child: Icon(Icons.music_note_rounded, color: AppColors.mutedText, size: 36),
                  ),
                if (widget.post.mediaURLs.isNotEmpty)
                  AspectRatio(
                    aspectRatio: 1.0,
                    child: PageView.builder(
                      itemCount: widget.post.mediaURLs.length,
                      onPageChanged: (idx) => setState(() => _currentCarouselIndex = idx),
                      itemBuilder: (context, index) {
                        return GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => FullScreenImageViewer(
                                  imageURLs: widget.post.mediaURLs,
                                  initialIndex: index,
                                ),
                              ),
                            );
                          },
                          child: ImageUtils.buildUniversalImage(
                            widget.post.mediaURLs[index],
                            fit: BoxFit.cover,
                            placeholder: (_, _) => Container(color: AppColors.secondaryBackground),
                            errorWidget: (_, _, _) => Container(
                              color: AppColors.secondaryBackground,
                              child: Center(
                                child: Icon(Icons.broken_image, color: AppColors.mutedText),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                // Instagram '1/4' Carousel Pill
                if (widget.post.mediaURLs.length > 1)
                  Positioned(
                    top: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        '${_currentCarouselIndex + 1}/${widget.post.mediaURLs.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),

                // Inline Sine Audio Toggle Button (bottom right, exact Instagram style)
                if (widget.post.hasMusic)
                  Positioned(
                    bottom: 12,
                    right: 12,
                    child: GestureDetector(
                      onTap: _toggleInlineAudio,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.7),
                          shape: BoxShape.circle,
                        ),
                        child: isLoadingAudio
                            ? const Padding(
                                padding: EdgeInsets.all(7),
                                child: CircularProgressIndicator(strokeWidth: 1.8, color: Colors.white),
                              )
                            : Icon(
                                isPlayingAudio ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                      ),
                    ),
                  ),

                if (_showHeartOverlay)
                  BurstHeartAnimation(
                    key: ValueKey(_heartBurstCounter),
                    onComplete: () {
                      if (mounted) setState(() => _showHeartOverlay = false);
                    },
                  ),
              ],
            ),
          ),

          // Instagram Action Bar
          PostActions(
            isLiked: isLiked,
            likesCount: likesCount,
            commentsCount: widget.post.commentsCount,
            carouselCount: widget.post.mediaURLs.length,
            carouselIndex: _currentCarouselIndex,
            commentsDisabled: widget.post.commentsDisabled,
            onLikeTap: () => _toggleLikeOptimistic(currentUser.uid),
            onCommentTap: () => _showComments(context),
            onShareTap: () {
              final author = authorAsync.value;
              _sharePost(context, author?.username ?? 'user');
            },
            isBookmarked: isBookmarked,
            onBookmarkTap: () => ref.read(postRepositoryProvider).toggleBookmarkPost(currentUser.uid, widget.post.postId),
          ),

          // Likes, Caption, Comments Preview & Timestamp
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!widget.post.hideLikeCount && likesCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      likesCount == 1 ? '1 like' : '$likesCount likes',
                      style: AppTextStyles.smBold,
                    ),
                  ),
                if (widget.post.caption.isNotEmpty)
                  authorAsync.when(
                    data: (author) {
                      if (author == null) return const SizedBox.shrink();
                      final chars = widget.post.caption.characters;
                      final needsTruncate = chars.length > 95 && !_isCaptionExpanded;
                      final displayCaption = needsTruncate
                          ? '${chars.take(95)}'
                          : widget.post.caption;

                      return GestureDetector(
                        onTap: needsTruncate ? () => setState(() => _isCaptionExpanded = true) : null,
                        behavior: HitTestBehavior.opaque,
                        child: RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(text: '${author.username} ', style: AppTextStyles.smBold),
                              ..._buildStyledCaptionSpans(displayCaption),
                              if (needsTruncate)
                                TextSpan(
                                  text: '... more',
                                  style: AppTextStyles.smMuted.copyWith(fontSize: 13.5),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                    loading: () => const SizedBox.shrink(),
                    error: (_, _) => const SizedBox.shrink(),
                  ),
                if (!widget.post.commentsDisabled && widget.post.commentsCount > 0)
                  GestureDetector(
                    onTap: () => _showComments(context),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text(
                        widget.post.commentsCount == 1
                            ? 'View 1 comment'
                            : 'View all ${widget.post.commentsCount} comments',
                        style: AppTextStyles.smMuted.copyWith(fontSize: 13.5),
                      ),
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  timeago.format(widget.post.createdAt),
                  style: AppTextStyles.xsRegular.copyWith(fontSize: 11.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
