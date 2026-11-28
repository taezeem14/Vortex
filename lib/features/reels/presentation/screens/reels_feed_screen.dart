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
import '../../../home/presentation/screens/home_screen.dart';
import '../../../music/presentation/widgets/audio_lyrics_sheet.dart';
import '../../../music/services/audio_preview_manager.dart';
import '../../../profile/providers/user_providers.dart';
import '../../models/reel_model.dart';
import '../../providers/reel_providers.dart';
import '../widgets/mute_feedback_overlay.dart';
import '../widgets/reel_comments_sheet.dart';

/// Authentic Instagram Reels vertical player with active-tab/lifecycle pause handling,
/// creator Follow pill, Sine Audio & Synced Lyrics sheet, and double-tap heart.
class ReelsFeedScreen extends ConsumerStatefulWidget {
  final String? initialReelId;

  const ReelsFeedScreen({super.key, this.initialReelId});

  @override
  ConsumerState<ReelsFeedScreen> createState() => _ReelsFeedScreenState();
}

class _ReelsFeedScreenState extends ConsumerState<ReelsFeedScreen> with WidgetsBindingObserver {
  PageController? _pageController;
  int _currentPage = 0;
  bool _isAppResumed = true;
  bool _isOverlayPushed = false;
  bool _appliedInitialReel = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant ReelsFeedScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialReelId != oldWidget.initialReelId) {
      _appliedInitialReel = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed != _isAppResumed && mounted) {
      setState(() => _isAppResumed = resumed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reelsAsync = ref.watch(reelsStreamProvider);
    final activeTab = ref.watch(activeTabIndexProvider);
    final isTabActive = activeTab == 2 && _isAppResumed && !_isOverlayPushed;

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

          if (!_appliedInitialReel && widget.initialReelId != null) {
            final idx = reels.indexWhere((r) => r.reelId == widget.initialReelId);
            if (idx >= 0) {
              _currentPage = idx;
              _pageController?.dispose();
              _pageController = PageController(initialPage: idx);
            }
            _appliedInitialReel = true;
          }
          _pageController ??= PageController(initialPage: _currentPage.clamp(0, reels.length - 1));
          if (_currentPage >= reels.length) {
            _currentPage = reels.length - 1;
          }

          return Stack(
            children: [
              PageView.builder(
                controller: _pageController,
                scrollDirection: Axis.vertical,
                onPageChanged: (idx) => setState(() => _currentPage = idx),
                itemCount: reels.length,
                itemBuilder: (context, index) => ReelVideoPlayerItem(
                  key: ValueKey(reels[index].reelId),
                  reel: reels[index],
                  isActive: isTabActive && _currentPage == index,
                ),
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
                      onPressed: () async {
                        setState(() => _isOverlayPushed = true);
                        await context.push('/upload-reel');
                        if (mounted) setState(() => _isOverlayPushed = false);
                      },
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
  final bool isActive;

  const ReelVideoPlayerItem({
    super.key,
    required this.reel,
    this.isActive = true,
  });

  @override
  ConsumerState<ReelVideoPlayerItem> createState() => _ReelVideoPlayerItemState();
}

class _ReelVideoPlayerItemState extends ConsumerState<ReelVideoPlayerItem> {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _hasError = false;
  bool _isSheetOpen = false;
  bool _isMuted = false;
  bool _showMuteOverlay = false;
  int _muteToggleCounter = 0;
  bool _showHeartOverlay = false;
  int _heartBurstCounter = 0;
  bool? _isLikedOptimistic;
  int? _likesCountOptimistic;

  @override
  void initState() {
    super.initState();
    _initVideo();
  }

  @override
  void didUpdateWidget(covariant ReelVideoPlayerItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reel.videoURL != widget.reel.videoURL) {
      _controller?.dispose();
      _controller = null;
      _isInitialized = false;
      _hasError = false;
      _initVideo();
      return;
    }
    if (oldWidget.isActive != widget.isActive) {
      _syncPlaybackState();
    }
  }

  void _syncPlaybackState() {
    final c = _controller;
    if (!_isInitialized || c == null) return;
    if (widget.isActive && !_isSheetOpen) {
      AudioPreviewManager.instance.stop();
      c.play();
    } else {
      c.pause();
    }
  }

  Future<void> _initVideo() async {
    final controller = VideoPlayerController.networkUrl(Uri.parse(widget.reel.videoURL));
    _controller = controller;
    try {
      await controller.initialize();
      if (!mounted || _controller != controller) {
        await controller.dispose();
        return;
      }
      await controller.setLooping(true);
      await controller.setVolume(_isMuted ? 0.0 : 1.0);
      setState(() {
        _isInitialized = true;
        _hasError = false;
      });
      if (widget.isActive && !_isSheetOpen) {
        AudioPreviewManager.instance.stop();
        await controller.play();
      }
    } catch (e) {
      debugPrint('Error initializing reel video: $e');
      if (mounted && _controller == controller) {
        setState(() => _hasError = true);
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _toggleMute() {
    if (!_isInitialized || _controller == null) return;
    HapticFeedback.lightImpact();
    setState(() {
      _isMuted = !_isMuted;
      _controller!.setVolume(_isMuted ? 0.0 : 1.0);
      _muteToggleCounter++;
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
    _isSheetOpen = true;
    _controller?.pause();
    AudioLyricsSheet.show(
      context,
      song: song,
      clipStartMs: widget.reel.clipStartMs,
    ).then((_) {
      _isSheetOpen = false;
      if (mounted && _isInitialized && widget.isActive) _controller?.play();
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(currentUserDocProvider).value;
    final isLiked =
        _isLikedOptimistic ?? (currentUser != null && widget.reel.likes.contains(currentUser.uid));
    final likesCount = _likesCountOptimistic ?? widget.reel.likes.length;
    final authorAsync = ref.watch(userProfileStreamProvider(widget.reel.authorId));
    final videoSize = _controller?.value.size ?? Size.zero;

    return GestureDetector(
      onTap: _toggleMute,
      onDoubleTap: () {
        if (currentUser != null) _handleDoubleTapLike(currentUser.uid);
      },
      onLongPressStart: (_) {
        if (_isInitialized && (_controller?.value.isPlaying ?? false)) {
          _controller?.pause();
        }
      },
      onLongPressEnd: (_) {
        if (_isInitialized && widget.isActive && !(_controller?.value.isPlaying ?? false)) {
          _controller?.play();
        }
      },
      behavior: HitTestBehavior.opaque,
      child: Stack(
        children: [
          Positioned.fill(
            child: _hasError
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline, color: Colors.white54, size: 42),
                        const SizedBox(height: 10),
                        const Text('Could not play reel', style: TextStyle(color: Colors.white70)),
                        TextButton(
                          onPressed: () {
                            setState(() => _hasError = false);
                            _controller?.dispose();
                            _initVideo();
                          },
                          child: const Text('Retry', style: TextStyle(color: AppColors.instagramBlue)),
                        ),
                      ],
                    ),
                  )
                : (_isInitialized && _controller != null && videoSize.width > 0 && videoSize.height > 0)
                    ? FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width: videoSize.width,
                          height: videoSize.height,
                          child: VideoPlayer(_controller!),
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
                key: ValueKey(_muteToggleCounter),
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
                            _controller?.pause();
                            context.push('/profile/${author.uid}').then((_) {
                              if (mounted && widget.isActive && !_isSheetOpen) _controller?.play();
                            });
                          },
                          child: AppAvatar(imageUrl: author.photoURL, radius: 17),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: GestureDetector(
                            onTap: () {
                              _controller?.pause();
                              context.push('/profile/${author.uid}').then((_) {
                                if (mounted && widget.isActive && !_isSheetOpen) _controller?.play();
                              });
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
                if (currentUser != null &&
                    (widget.reel.authorId == currentUser.uid ||
                        currentUser.isAdmin ||
                        currentUser.username.toLowerCase() == 'taezeem')) ...[
                  GestureDetector(
                    onTap: () async {
                      _controller?.pause();
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (dialogCtx) => AlertDialog(
                          backgroundColor: AppColors.elevatedSurface,
                          title: const Text('Delete Reel?'),
                          content: const Text('Are you sure you want to delete this Reel?'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dialogCtx, false),
                              child: const Text('Cancel'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(dialogCtx, true),
                              child: const Text('Delete', style: TextStyle(color: Color(0xFFED4956))),
                            ),
                          ],
                        ),
                      );
                      if (confirm == true) {
                        try {
                          await ref.read(reelRepositoryProvider).deleteReel(widget.reel.reelId);
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Failed to delete reel: $e'),
                                backgroundColor: AppColors.destructive,
                              ),
                            );
                          }
                        }
                      } else if (mounted && widget.isActive && !_isSheetOpen) {
                        _controller?.play();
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
                              errorWidget: (_, _, _) =>
                                  const Icon(Icons.music_note, color: Colors.white, size: 16),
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
