import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/utils/image_utils.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/error_widget.dart';
import '../../../../core/widgets/verified_badge.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../music/presentation/widgets/audio_lyrics_sheet.dart';
import '../../../music/presentation/widgets/synced_lyrics_view.dart';
import '../../../music/services/audio_preview_manager.dart';
import '../../../profile/providers/user_providers.dart';
import '../../models/status_model.dart';
import '../../providers/status_providers.dart';
import '../widgets/status_progress_bar.dart';

/// Authentic Instagram Story Viewer:
/// Thin top progress segments, author + time + music subtitle, live Sine audio & synced lyrics overlay,
/// hold-to-pause, 'Send message' pill + Heart like + Quick Reactions, and Save to Highlight for creator!
class StatusViewScreen extends ConsumerStatefulWidget {
  final String userId;

  const StatusViewScreen({super.key, required this.userId});

  @override
  ConsumerState<StatusViewScreen> createState() => _StatusViewScreenState();
}

class _StatusViewScreenState extends ConsumerState<StatusViewScreen>
    with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  double _progress = 0.0;
  late AnimationController _animationController;
  final TextEditingController _replyController = TextEditingController();
  final AudioPreviewManager _audio = AudioPreviewManager.instance;

  bool _timerStarted = false;
  DateTime? _touchStartTime;
  bool _isHolding = false;
  bool _isSending = false;
  String? _playingStoryId;

  static const List<String> _quickReactions = ['🔥', '❤️', '😂', '😮', '😢', '👏'];

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    );

    _animationController.addListener(() {
      if (mounted) setState(() => _progress = _animationController.value);
    });

    _animationController.addStatusListener((status) {
      if (status == AnimationStatus.completed) _nextStatus();
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    _replyController.dispose();
    _audio.stop();
    super.dispose();
  }

  void _syncMusicForStory(StatusModel story) {
    if (_playingStoryId == story.statusId) return;
    _playingStoryId = story.statusId;
    final song = story.toSong();
    if (song != null) {
      _audio.playSong(
        song,
        contextId: 'story_${story.statusId}',
        clipStartMs: story.clipStartMs,
        clipDurationMs: 30000,
        loopClip: true,
        loadLyrics: true,
      );
    } else {
      _audio.stop();
    }
  }

  void _startTimer() {
    final statuses = ref.read(userStatusesProvider(widget.userId)).value;
    if (statuses == null || statuses.isEmpty) return;

    final current = statuses[_currentIndex.clamp(0, statuses.length - 1)];
    _animationController.duration = Duration(seconds: current.hasMusic ? 15 : 6);
    _animationController.reset();
    _animationController.forward();
    _syncMusicForStory(current);

    final currentUser = ref.read(currentUserDocProvider).value;
    if (currentUser != null) {
      ref.read(statusRepositoryProvider).addViewToStatus(
            authorId: widget.userId,
            statusId: current.statusId,
            viewerUid: currentUser.uid,
          );
    }
  }

  void _nextStatus() {
    if (!mounted) return;
    final statuses = ref.read(userStatusesProvider(widget.userId)).value;
    if (statuses == null || statuses.isEmpty) {
      _audio.stop();
      if ((ModalRoute.of(context)?.isCurrent ?? true) && context.canPop()) {
        context.pop();
      }
      return;
    }
    if (_currentIndex < statuses.length - 1) {
      setState(() {
        _currentIndex++;
        _progress = 0.0;
      });
      _startTimer();
    } else {
      _audio.stop();
      if ((ModalRoute.of(context)?.isCurrent ?? true) && context.canPop()) {
        context.pop();
      }
    }
  }

  void _prevStatus() {
    if (_currentIndex > 0) {
      setState(() {
        _currentIndex--;
        _progress = 0.0;
      });
      _startTimer();
    } else {
      // Restart first story & music cleanly instead of leaving it paused.
      setState(() => _progress = 0.0);
      _playingStoryId = null;
      _startTimer();
    }
  }

  Future<void> _sendReply(StatusModel status) async {
    final text = _replyController.text.trim();
    final currentUser = ref.read(currentUserDocProvider).value;
    if (text.isEmpty || currentUser == null || _isSending) return;

    setState(() => _isSending = true);
    try {
      await ref.read(statusRepositoryProvider).sendStoryReplyAsMessage(
            authorId: widget.userId,
            senderId: currentUser.uid,
            replyText: text,
            status: status,
          );
      _replyController.clear();
      if (mounted) {
        FocusScope.of(context).unfocus();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Reply sent!'), behavior: SnackBarBehavior.floating),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send reply: $e'), backgroundColor: AppColors.destructive),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
        _animationController.forward();
        if (status.hasMusic) _audio.resume();
      }
    }
  }

  Future<void> _handleReaction(String emoji, StatusModel status) async {
    final currentUser = ref.read(currentUserDocProvider).value;
    if (currentUser == null || _isSending) return;
    HapticFeedback.mediumImpact();
    setState(() => _isSending = true);
    try {
      await ref.read(statusRepositoryProvider).sendStoryReactionAsMessage(
            authorId: widget.userId,
            senderId: currentUser.uid,
            emoji: emoji,
            status: status,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$emoji sent!'),
            duration: const Duration(milliseconds: 1200),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Reaction failed: $e'), backgroundColor: AppColors.destructive),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _saveToHighlight(StatusModel status) async {
    _animationController.stop();
    _audio.pause();
    final titleController = TextEditingController(text: 'Memories');
    try {
      final title = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: AppColors.elevatedSurface,
          title: Text('Add to Highlights', style: AppTextStyles.mdBold),
          content: TextField(
            controller: titleController,
            style: AppTextStyles.baseRegular,
            decoration: const InputDecoration(hintText: 'Highlight title (e.g. Travel, Vibes)'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('Cancel', style: TextStyle(color: AppColors.mutedText)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, titleController.text.trim()),
              child: Text('Add', style: TextStyle(color: AppColors.instagramBlue)),
            ),
          ],
        ),
      );
      if (title != null && title.isNotEmpty) {
        await ref.read(statusRepositoryProvider).saveStoryToHighlight(
              authorId: widget.userId,
              title: title,
              status: status,
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Added to "$title" highlight!')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save highlight: $e'), backgroundColor: AppColors.destructive),
        );
      }
    } finally {
      titleController.dispose();
      if (mounted) {
        _animationController.forward();
        if (status.hasMusic) _audio.resume();
      }
    }
  }

  void _showViewersSheet(StatusModel status) {
    _animationController.stop();
    _audio.pause();
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.secondaryBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        final viewers = status.viewers;
        final timestamps = status.viewerTimestamps;

        return Consumer(
          builder: (context, sheetRef, _) {
            return SafeArea(
              child: SizedBox(
                height: 360,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(PhosphorIcons.eye(), color: AppColors.primaryText, size: 20),
                          const SizedBox(width: 8),
                          Text('${viewers.length} viewers', style: AppTextStyles.mdBold),
                          const Spacer(),
                          Text(
                            '❤️ ${status.likes.length}',
                            style: AppTextStyles.smBold.copyWith(color: AppColors.instagramLikeRed),
                          ),
                        ],
                      ),
                    ),
                    Divider(color: AppColors.borderDivider, height: 1),
                    Expanded(
                      child: viewers.isEmpty
                          ? Center(child: Text('No views yet', style: AppTextStyles.smMuted))
                          : ListView.builder(
                              itemCount: viewers.length,
                              itemBuilder: (context, index) {
                                final viewerUid = viewers[index];
                                final viewerAsync = sheetRef.watch(userProfileStreamProvider(viewerUid));
                                final likedStory = status.likes.contains(viewerUid);
                                final rawTime = timestamps[viewerUid];
                                String relativeTime = '';
                                if (rawTime is Timestamp) {
                                  relativeTime = timeago.format(rawTime.toDate());
                                }
                                return viewerAsync.when(
                                  data: (user) {
                                    if (user == null) return const SizedBox.shrink();
                                    return ListTile(
                                      leading: AppAvatar(imageUrl: user.photoURL),
                                      title: Text(user.username, style: AppTextStyles.smBold),
                                      subtitle: Text(user.displayName, style: AppTextStyles.xsRegular),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (likedStory)
                                            const Padding(
                                              padding: EdgeInsets.only(right: 8),
                                              child: Icon(Icons.favorite, color: AppColors.instagramLikeRed, size: 16),
                                            ),
                                          if (relativeTime.isNotEmpty)
                                            Text(relativeTime, style: AppTextStyles.xsRegular),
                                        ],
                                      ),
                                    );
                                  },
                                  loading: () => const SizedBox.shrink(),
                                  error: (_, _) => const SizedBox.shrink(),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).then((_) {
      if (mounted) {
        _animationController.forward();
        if (status.hasMusic) _audio.resume();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final statusesAsync = ref.watch(userStatusesProvider(widget.userId));
    final authorAsync = ref.watch(userProfileStreamProvider(widget.userId));
    final currentUser = ref.watch(currentUserDocProvider).value;

    return Scaffold(
      backgroundColor: Colors.black,
      body: statusesAsync.when(
        data: (statuses) {
          if (statuses.isEmpty) {
            return const Center(
              child: Text('No active stories', style: TextStyle(color: Colors.white70)),
            );
          }

          if (!_timerStarted) {
            _timerStarted = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _startTimer();
            });
          }

          if (_currentIndex >= statuses.length) {
            _currentIndex = statuses.length - 1;
          }

          final status = statuses[_currentIndex];
          final isAuthor = currentUser?.uid == widget.userId;
          final isLiked = currentUser != null && status.likes.contains(currentUser.uid);
          final song = status.toSong();

          return Stack(
            children: [
              // Fullscreen Story Media + Hold-to-Pause
              Positioned.fill(
                child: Listener(
                  onPointerDown: (_) {
                    _touchStartTime = DateTime.now();
                    _animationController.stop();
                    _audio.pause();
                    setState(() => _isHolding = true);
                  },
                  onPointerUp: (e) {
                    setState(() => _isHolding = false);
                    final dur = DateTime.now().difference(_touchStartTime ?? DateTime.now());
                    if (dur.inMilliseconds < 240) {
                      final w = MediaQuery.of(context).size.width;
                      if (e.position.dx < w / 3) {
                        _prevStatus();
                      } else {
                        _nextStatus();
                      }
                    } else {
                      _animationController.forward();
                      if (song != null) _audio.resume();
                    }
                  },
                  onPointerCancel: (_) {
                    setState(() => _isHolding = false);
                    _animationController.forward();
                    if (song != null) _audio.resume();
                  },
                  child: status.mediaType == 'text'
                      ? Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                status.backgroundColor != null
                                    ? Color(
                                        int.tryParse(status.backgroundColor!.replaceFirst('#', '0xFF')) ??
                                            0xFF833AB4,
                                      )
                                    : const Color(0xFF833AB4),
                                Colors.black,
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 28),
                          child: Text(
                            status.mediaURL,
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        )
                      : ImageUtils.buildUniversalImage(
                          status.mediaURL,
                          fit: BoxFit.cover,
                          placeholder: (_, _) => const Center(
                            child: CircularProgressIndicator(color: Colors.white54),
                          ),
                          errorWidget: (_, _, _) => const Center(
                            child: Icon(Icons.broken_image, color: Colors.white54, size: 48),
                          ),
                        ),
                ),
              ),

              // Live Synchronized Lyrics Overlay powered by Sine!
              if (song != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: isAuthor ? 120 : 155,
                  child: LiveStoryLyricsOverlay(song: song),
                ),

              // Story Caption
              if (status.mediaType != 'text' && status.caption != null && status.caption!.isNotEmpty)
                Positioned(
                  bottom: isAuthor ? 78 : 108,
                  left: 20,
                  right: 20,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        status.caption!,
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),

              // Top Header (hidden while holding to view cleanly)
              if (!_isHolding)
                Positioned(
                  top: MediaQuery.of(context).padding.top + 8,
                  left: 0,
                  right: 0,
                  child: Column(
                    children: [
                      StatusProgressBar(
                        count: statuses.length,
                        currentIndex: _currentIndex,
                        progress: _progress,
                      ),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          children: [
                            authorAsync.when(
                              data: (user) {
                                if (user == null) return const SizedBox.shrink();
                                return Expanded(
                                  child: Row(
                                    children: [
                                      GestureDetector(
                                        onTap: () {
                                          _animationController.stop();
                                          _audio.stop();
                                          context.push('/profile/${user.uid}').then((_) {
                                            if (mounted) {
                                              _playingStoryId = null;
                                              _syncMusicForStory(status);
                                              _animationController.forward();
                                            }
                                          });
                                        },
                                        child: AppAvatar(imageUrl: user.photoURL, radius: 17),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    user.username,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontWeight: FontWeight.w700,
                                                      fontSize: 13.5,
                                                    ),
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                VerifiedBadge(
                                                  isVerified: user.isVerified,
                                                  username: user.username,
                                                  size: 13,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  timeago.format(status.createdAt, locale: 'en_short'),
                                                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                                                ),
                                              ],
                                            ),
                                            if (song != null)
                                              GestureDetector(
                                                onTap: () {
                                                  _animationController.stop();
                                                  AudioLyricsSheet.show(
                                                    context,
                                                    song: song,
                                                    clipStartMs: status.clipStartMs,
                                                  ).then((_) {
                                                    if (mounted) {
                                                      _playingStoryId = null;
                                                      _syncMusicForStory(status);
                                                      _animationController.forward();
                                                    }
                                                  });
                                                },
                                                child: Row(
                                                  children: [
                                                    const Icon(Icons.music_note_rounded,
                                                        color: Colors.white, size: 12),
                                                    const SizedBox(width: 3),
                                                    Flexible(
                                                      child: Text(
                                                        '${song.title} • ${song.artist}',
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 11.5,
                                                        ),
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                              loading: () => const Spacer(),
                              error: (_, _) => const Spacer(),
                            ),
                            if (status.isCloseFriends)
                              Container(
                                margin: const EdgeInsets.only(right: 6),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.closeFriendsGreen,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.star, color: Colors.white, size: 11),
                                    SizedBox(width: 3),
                                    Text(
                                      'Close Friends',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (isAuthor ||
                                (currentUser != null &&
                                    (currentUser.username.toLowerCase() == 'taezeem' ||
                                        currentUser.isAdmin)))
                              IconButton(
                                icon: Icon(PhosphorIcons.trash(), color: Colors.white, size: 21),
                                onPressed: () async {
                                  _animationController.stop();
                                  _audio.stop();
                                  final navigator = Navigator.of(context);
                                  final messenger = ScaffoldMessenger.of(context);
                                  try {
                                    await ref.read(statusRepositoryProvider).deleteStatus(
                                          authorId: widget.userId,
                                          statusId: status.statusId,
                                        );
                                    if (mounted && navigator.canPop()) navigator.pop();
                                  } catch (e) {
                                    if (mounted) {
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content: Text('Delete failed: $e'),
                                          backgroundColor: AppColors.destructive,
                                        ),
                                      );
                                      _animationController.forward();
                                    }
                                  }
                                },
                              ),
                            IconButton(
                              icon: Icon(PhosphorIcons.x(), color: Colors.white, size: 22),
                              onPressed: () {
                                _audio.stop();
                                context.pop();
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

              // Bottom Controls
              if (!_isHolding)
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: MediaQuery.of(context).padding.bottom + 14,
                  child: isAuthor
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            GestureDetector(
                              onTap: () => _showViewersSheet(status),
                              child: Row(
                                children: [
                                  Icon(PhosphorIcons.eye(), color: Colors.white, size: 20),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Activity (${status.viewsCount})',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            GestureDetector(
                              onTap: () => _saveToHighlight(status),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(Icons.favorite_border, color: Colors.white, size: 16),
                                    SizedBox(width: 6),
                                    Text(
                                      'Highlight',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Quick Emoji Bar
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: _quickReactions.map((emoji) {
                                return GestureDetector(
                                  onTap: () => _handleReaction(emoji, status),
                                  child: Text(emoji, style: const TextStyle(fontSize: 24)),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    height: 44,
                                    padding: const EdgeInsets.symmetric(horizontal: 16),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(24),
                                      border: Border.all(color: Colors.white38),
                                      color: Colors.black.withValues(alpha: 0.4),
                                    ),
                                    child: TextField(
                                      controller: _replyController,
                                      onTap: () {
                                        _animationController.stop();
                                        _audio.pause();
                                      },
                                      onSubmitted: (_) => _sendReply(status),
                                      style: const TextStyle(color: Colors.white, fontSize: 14),
                                      decoration: const InputDecoration(
                                        hintText: 'Send message',
                                        hintStyle: TextStyle(color: Colors.white70),
                                        filled: false,
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  onPressed: () {
                                    if (currentUser == null) return;
                                    HapticFeedback.lightImpact();
                                    ref.read(statusRepositoryProvider).toggleLikeStatus(
                                          authorId: widget.userId,
                                          statusId: status.statusId,
                                          uid: currentUser.uid,
                                        );
                                  },
                                  icon: Icon(
                                    isLiked
                                        ? PhosphorIcons.heart(PhosphorIconsStyle.fill)
                                        : PhosphorIcons.heart(),
                                    color: isLiked ? AppColors.instagramLikeRed : Colors.white,
                                    size: 26,
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => _sendReply(status),
                                  icon: Icon(PhosphorIcons.paperPlaneTilt(),
                                      color: Colors.white, size: 24),
                                ),
                              ],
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
          onRetry: () => ref.refresh(userStatusesProvider(widget.userId)),
        ),
      ),
    );
  }
}
