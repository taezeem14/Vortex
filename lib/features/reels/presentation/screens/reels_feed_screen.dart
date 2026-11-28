import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:video_player/video_player.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/error_widget.dart';
import '../../../../core/widgets/verified_badge.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../feed/presentation/widgets/burst_heart_animation.dart';
import '../../../feed/presentation/widgets/share_post_sheet.dart';
import '../../../music/presentation/widgets/audio_lyrics_sheet.dart';
import '../../../profile/providers/user_providers.dart';
import '../../models/reel_model.dart';
import '../../providers/reel_providers.dart';
import '../widgets/mute_feedback_overlay.dart';
import '../widgets/reel_comments_sheet.dart';

/// Authentic Instagram Reels vertical player with "Reels" header, creator Follow pill,
/// Sine Audio & Synced Lyrics sheet, square rounded audio art box, and double-tap heart.
class ReelsFeedScreen extends ConsumerWidget {
  const ReelsFeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reelsAsync = ref.watch(reelsStreamProvider);

    return Scaffold(
      backgroundColor: Colors.black,
      body: reelsAsync.when(
        data: (reels) {
          if (reels.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(PhosphorIcons.filmReel(), size: 60, color: Colors.white54),
                  const SizedBox(height: 14),
                  const Text(
                    'No Reels yet',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () => context.push('/upload-reel'),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Create Reel'),
                  ),
                ],
              ),
            );
          }

          return Stack(
            children: [
              PageView.builder(
                scrollDirection: Axis.vertical,
                itemCount: reels.length,
                itemBuilder: (context, index) => ReelVideoPlayerItem(reel: reels[index]),
              ),
              Positioned(
                top: MediaQuery.of(context).padding.top + 10,
                left: 16,
                right: 12,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Reels',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    IconButton(
                      icon: Icon(PhosphorIcons.camera(), color: Colors.white, size: 26),
                      onPressed: () => context.push('/upload-reel'),
                      tooltip: 'Create Reel',
                    ),
                  ],
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator(color: Colors.white)),
        error: (err, _) => AppErrorWidget(
          message: err.toString(),
          onRetry: () => ref.refresh(reelsStreamProvider),
        ),
      ),
    );
  }
}

class ReelVideoPlayerItem extends ConsumerStatefulWidget {
  final ReelModel reel;

  const ReelVideoPlayerItem({super.key, required this.reel});

  @override
  ConsumerState<ReelVideoPlayerItem> createState() => _ReelVideoPlayerItemState();
}

class _ReelVideoPlayerItemState extends ConsumerState<ReelVideoPlayerItem> {
  late VideoPlayerController _controller;
  bool _isInitialized = false;
  bool _isMuted = false;
  bool _showMuteOverlay = false;
  bool _showHeartOverlay = false;
  int _heartBurstCounter = 0;
  bool? _isLikedOptimistic;
  int? _likesCountOptimistic;

  @override
  void initState() {
    super.initState();
    _initVideo();
  }

  Future<void> _initVideo() async {
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.reel.videoURL));
    try {
      await _controller.initialize();
      if (mounted) {
        setState(() => _isInitialized = true);
        await _controller.setLooping(true);
        await _controller.play();
      }
    } catch (e) {
      debugPrint('Error initializing reel video: $e');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggleMute() {
    if (!_isInitialized) return;
    HapticFeedback.lightImpact();
    setState(() {
      _isMuted = !_isMuted;
      _controller.setVolume(_isMuted ? 0.0 : 1.0);
      _showMuteOverlay = true;
    });
  }

  void _handleDoubleTapLike(String currentUid) {
    final currentlyLiked = _isLikedOptimistic ?? widget.reel.likes.contains(currentUid);
    if (!currentlyLiked) _toggleLike(currentUid);
    HapticFeedback.mediumImpact();
    setState(() {
      _heartBurstCounter++;
      _showHeartOverlay = true;
    });
  }

  void _toggleLike(String currentUid) async {
    final currentlyLiked = _isLikedOptimistic ?? widget.reel.likes.contains(currentUid);
    final count = _likesCountOptimistic ?? widget.reel.likes.length;
    setState(() {
      _isLikedOptimistic = !currentlyLiked;
      _likesCountOptimistic = _isLikedOptimistic! ? count + 1 : count - 1;
    });
    try {
      await ref.read(reelRepositoryProvider).toggleLikeReel(widget.reel.reelId, currentUid);
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLikedOptimistic = currentlyLiked;
          _likesCountOptimistic = count;
        });
      }
    }
  }

  void _openAudioSheet() {
    final song = widget.reel.toSong();
    if (song == null) return;
    _controller.pause();
    AudioLyricsSheet.show(
      context,
      song: song,
      clipStartMs: widget.reel.clipStartMs,
    ).then((_) {
      if (mounted && _isInitialized) _controller.play();
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(currentUserDocProvider).value;
    final isLiked =
        _isLikedOptimistic ?? (currentUser != null && widget.reel.likes.contains(currentUser.uid));
    final likesCount = _likesCountOptimistic ?? widget.reel.likes.length;
    final authorAsync = ref.watch(userProfileStreamProvider(widget.reel.authorId));

    return GestureDetector(
      onTap: _toggleMute,
      onDoubleTap: () {
        if (currentUser != null) _handleDoubleTapLike(currentUser.uid);
      },
      onLongPressStart: (_) {
        if (_isInitialized && _controller.value.isPlaying) {
          _controller.pause();
        }
      },
      onLongPressEnd: (_) {
        if (_isInitialized && !_controller.value.isPlaying) {
          _controller.play();
        }
      },
      behavior: HitTestBehavior.opaque,
      child: Stack(
        children: [
          Positioned.fill(
            child: _isInitialized
                ? FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox(
                      width: _controller.value.size.width,
                      height: _controller.value.size.height,
                      child: VideoPlayer(_controller),
                    ),
                  )
                : const Center(child: CircularProgressIndicator(color: Colors.white54)),
          ),

          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.transparent, Colors.black87],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.6, 1.0],
                ),
              ),
            ),
          ),

          if (_showHeartOverlay)
            Center(
              child: BurstHeartAnimation(
                key: ValueKey(_heartBurstCounter),
                size: 120,
                onComplete: () {
                  if (mounted) setState(() => _showHeartOverlay = false);
                },
              ),
            ),

          if (_showMuteOverlay)
            Center(
              child: MuteFeedbackOverlay(
                isMuted: _isMuted,
                onComplete: () {
                  if (mounted) setState(() => _showMuteOverlay = false);
                },
              ),
            ),

          // Bottom-left Author, Outlined Follow Button, Caption & Audio Pill
          Positioned(
            left: 14,
            bottom: 20,
            right: 78,
            child: authorAsync.when(
              data: (author) {
                if (author == null) return const SizedBox.shrink();
                final isSelf = currentUser?.uid == author.uid;
                final isFollowing = currentUser?.following.contains(author.uid) ?? false;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () {
                            _controller.pause();
                            context.push('/profile/${author.uid}');
                          },
                          child: AppAvatar(imageUrl: author.photoURL, radius: 17),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: GestureDetector(
                            onTap: () {
                              _controller.pause();
                              context.push('/profile/${author.uid}');
                            },
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    author.username,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                VerifiedBadge(
                                  isVerified: author.isVerified,
                                  username: author.username,
                                  size: 14,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (!isSelf && currentUser != null) ...[
                          const SizedBox(width: 10),
                          GestureDetector(
                            onTap: () {
                              if (isFollowing) {
                                ref.read(userRepositoryProvider).unfollowUser(currentUser.uid, author.uid);
                              } else {
                                ref.read(userRepositoryProvider).followUser(currentUser.uid, author.uid);
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(color: Colors.white70, width: 1),
                              ),
                              child: Text(
                                isFollowing ? 'Following' : 'Follow',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (widget.reel.caption.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        widget.reel.caption,
                        style: const TextStyle(color: Colors.white, fontSize: 13.5),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: widget.reel.hasMusic ? _openAudioSheet : null,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.music_note_rounded, color: Colors.white, size: 13),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                widget.reel.hasMusic
                                    ? '${widget.reel.audioTrack} • ${widget.reel.audioArtist ?? ''}'
                                    : '${author.username} • Original audio',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white, fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
            ),
          ),

          // Right Instagram Reels Action Stack
          Positioned(
            right: 12,
            bottom: 20,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: () {
                    if (currentUser != null) _toggleLike(currentUser.uid);
                  },
                  child: Icon(
                    isLiked ? PhosphorIcons.heart(PhosphorIconsStyle.fill) : PhosphorIcons.heart(),
                    color: isLiked ? AppColors.instagramLikeRed : Colors.white,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$likesCount',
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 18),
                GestureDetector(
                  onTap: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => ReelCommentsSheet(reelId: widget.reel.reelId),
                    );
                  },
                  child: Icon(PhosphorIcons.chatCircle(), color: Colors.white, size: 28),
                ),
                const SizedBox(height: 4),
                Text(
                  '${widget.reel.commentsCount}',
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 18),
                GestureDetector(
                  onTap: () {
                    final author = authorAsync.value;
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => SharePostSheet(
                        mediaURL: widget.reel.videoURL,
                        caption: widget.reel.caption,
                        authorUsername: author?.username ?? 'user',
                        mediaType: 'video',
                        shareTextPrefix: 'Shared a Reel by @${author?.username ?? 'user'}',
                      ),
                    );
                  },
                  child: Icon(PhosphorIcons.paperPlaneTilt(), color: Colors.white, size: 27),
                ),
                const SizedBox(height: 18),
                if (currentUser != null && widget.reel.authorId == currentUser.uid) ...[
                  GestureDetector(
                    onTap: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          backgroundColor: AppColors.elevatedSurface,
                          title: const Text('Delete Reel?'),
                          content: const Text('Are you sure you want to delete this Reel?'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Cancel'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Delete', style: TextStyle(color: Color(0xFFED4956))),
                            ),
                          ],
                        ),
                      );
                      if (confirm == true) {
                        await ref.read(reelRepositoryProvider).deleteReel(widget.reel.reelId);
                      }
                    },
                    child: Icon(PhosphorIcons.trash(), color: Colors.white, size: 24),
                  ),
                  const SizedBox(height: 18),
                ],
                // Authentic Instagram Square Rounded Audio Cover Box
                GestureDetector(
                  onTap: widget.reel.hasMusic ? _openAudioSheet : null,
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: Colors.white, width: 1.5),
                      color: Colors.black54,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(5.5),
                      child: widget.reel.audioArtworkUrl != null &&
                              widget.reel.audioArtworkUrl!.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: widget.reel.audioArtworkUrl!,
                              fit: BoxFit.cover,
                            )
                          : const Icon(Icons.music_note, color: Colors.white, size: 16),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
