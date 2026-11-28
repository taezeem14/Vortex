import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/verified_badge.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../music/presentation/widgets/synced_lyrics_view.dart';
import '../../../music/services/audio_preview_manager.dart';
import '../../../profile/models/user_model.dart';
import '../../models/note_model.dart';
import '../../providers/note_providers.dart';

/// Instagram Note Viewer sheet with live 30-second Sine audio playback,
/// real-time synchronized karaoke lyrics, Heart like, and quick DM reply!
class NoteDetailSheet extends ConsumerStatefulWidget {
  final NoteModel note;
  final UserModel author;
  final bool isMe;

  const NoteDetailSheet({
    super.key,
    required this.note,
    required this.author,
    required this.isMe,
  });

  static Future<void> show(
    BuildContext context, {
    required NoteModel note,
    required UserModel author,
    required bool isMe,
  }) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => NoteDetailSheet(note: note, author: author, isMe: isMe),
    );
  }

  @override
  ConsumerState<NoteDetailSheet> createState() => _NoteDetailSheetState();
}

class _NoteDetailSheetState extends ConsumerState<NoteDetailSheet> {
  final AudioPreviewManager _audio = AudioPreviewManager.instance;
  final TextEditingController _replyController = TextEditingController();
  late final String _ctxId;
  bool _isSending = false;
  bool _isLiking = false;
  bool _isDeleting = false;
  String? _replyError;
  late bool _likedOptimistic;
  late int _likesCount;

  @override
  void initState() {
    super.initState();
    _ctxId = 'note_${widget.note.noteId}';
    final currentUid = ref.read(authStateProvider).value?.uid ?? '';
    _likedOptimistic = widget.note.likes.contains(currentUid);
    _likesCount = widget.note.likes.length;

    _audio.addListener(_onAudioUpdate);
    final song = widget.note.toSong();
    if (song != null) {
      _audio.playSong(
        song,
        contextId: _ctxId,
        clipStartMs: widget.note.clipStartMs,
        clipDurationMs: widget.note.clipDurationMs,
        loopClip: true,
        loadLyrics: true,
      );
    }
  }

  @override
  void dispose() {
    _audio.removeListener(_onAudioUpdate);
    if (_audio.activeContextId == _ctxId) {
      _audio.stop();
    }
    _replyController.dispose();
    super.dispose();
  }

  void _onAudioUpdate() {
    if (mounted) setState(() {});
  }

  Future<void> _toggleLike() async {
    final currentUid = ref.read(authStateProvider).value?.uid;
    if (currentUid == null || _isLiking) return;
    HapticFeedback.lightImpact();
    final prevLiked = _likedOptimistic;
    final prevCount = _likesCount;
    setState(() {
      _isLiking = true;
      _likedOptimistic = !prevLiked;
      _likesCount = (prevCount + (_likedOptimistic ? 1 : -1)).clamp(0, 1 << 30);
    });
    try {
      await ref.read(noteRepositoryProvider).toggleLikeNote(widget.note.authorId, currentUid);
    } catch (_) {
      if (mounted) {
        setState(() {
          _likedOptimistic = prevLiked;
          _likesCount = prevCount;
        });
      }
    } finally {
      if (mounted) setState(() => _isLiking = false);
    }
  }

  Future<void> _sendReply() async {
    final text = _replyController.text.trim();
    final currentUid = ref.read(authStateProvider).value?.uid;
    if (text.isEmpty || currentUid == null || _isSending) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _isSending = true;
      _replyError = null;
    });
    try {
      await ref.read(noteRepositoryProvider).replyToNoteAsDm(
            note: widget.note,
            senderUid: currentUid,
            replyText: text,
          );
      if (mounted) {
        Navigator.pop(context);
        messenger.showSnackBar(
          SnackBar(
            content: Text('Reply sent to @${widget.author.username}'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _replyError = 'Failed to send reply. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final song = widget.note.toSong();
    final isPlaying = _audio.isPlayingContext(_ctxId);
    final isLoading = _audio.isLoadingContext(_ctxId);
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;
    final showLyricsPanel = song != null && !keyboardOpen;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * (showLyricsPanel ? 0.78 : 0.56),
        ),
        decoration: BoxDecoration(
          color: AppColors.secondaryBackground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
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
              // Author Header
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 14, 10),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        Navigator.pop(context);
                        context.push('/profile/${widget.author.uid}');
                      },
                      child: AppAvatar(imageUrl: widget.author.photoURL, radius: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  widget.author.username,
                                  style: AppTextStyles.baseBold,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              VerifiedBadge(
                                isVerified: widget.author.isVerified,
                                username: widget.author.username,
                                isAdminUser: widget.author.isAdmin,
                                size: 14,
                              ),
                            ],
                          ),
                          Text(
                            'Shared ${timeago.format(widget.note.createdAt)}${widget.note.isCloseFriends ? ' • Close Friends' : ''}',
                            style: AppTextStyles.xsRegular,
                          ),
                        ],
                      ),
                    ),
                    if (!widget.isMe)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed: _toggleLike,
                            icon: Icon(
                              _likedOptimistic
                                  ? PhosphorIcons.heart(PhosphorIconsStyle.fill)
                                  : PhosphorIcons.heart(),
                              color: _likedOptimistic
                                  ? AppColors.instagramLikeRed
                                  : AppColors.primaryText,
                            ),
                          ),
                          if (_likesCount > 0)
                            Text('$_likesCount', style: AppTextStyles.xsBold),
                        ],
                      ),
                  ],
                ),
              ),
              // Thought Text Bubble
              if (widget.note.text.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.elevatedSurface,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      widget.note.text,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.mdBold,
                    ),
                  ),
                ),
              // Music Card + Synchronized Lyrics (Sine Engine!)
              if (song != null) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBackground,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.borderDivider),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: song.artworkUrl.isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: song.artworkUrl,
                                  width: 44,
                                  height: 44,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, _, _) => _fallbackArt(),
                                )
                              : _fallbackArt(),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                song.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.smBold,
                              ),
                              Text(
                                song.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.xsRegular,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: isLoading
                              ? null
                              : () {
                                  if (isPlaying) {
                                    _audio.pause();
                                  } else {
                                    _audio.playSong(
                                      song,
                                      contextId: _ctxId,
                                      clipStartMs: widget.note.clipStartMs,
                                      clipDurationMs: widget.note.clipDurationMs,
                                    );
                                  }
                                },
                          icon: isLoading
                              ? SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.instagramBlue,
                                  ),
                                )
                              : Icon(
                                  isPlaying
                                      ? Icons.pause_circle_filled
                                      : Icons.play_circle_filled,
                                  color: AppColors.primaryText,
                                  size: 36,
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (showLyricsPanel)
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      margin: const EdgeInsets.fromLTRB(18, 4, 18, 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0A0A0A),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.borderDivider),
                      ),
                      child: SyncedLyricsView(song: song),
                    ),
                  ),
              ],
              if (_replyError != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
                  child: Text(
                    _replyError!,
                    style: AppTextStyles.xsRegular.copyWith(color: AppColors.destructive),
                  ),
                ),
              // Own Note Controls OR Quick Reply Bar
              if (widget.isMe)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                  child: Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(context);
                            context.push('/create-note');
                          },
                          child: const Text('Leave a new note'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        height: 42,
                        child: TextButton(
                          onPressed: _isDeleting
                              ? null
                              : () async {
                                  final navigator = Navigator.of(context);
                                  setState(() => _isDeleting = true);
                                  try {
                                    await ref
                                        .read(noteRepositoryProvider)
                                        .deleteNote(widget.note.authorId);
                                    if (mounted) navigator.pop();
                                  } catch (_) {
                                    if (mounted) {
                                      setState(() {
                                        _isDeleting = false;
                                        _replyError = 'Failed to delete note';
                                      });
                                    }
                                  }
                                },
                          child: Text(
                            _isDeleting ? 'Deleting...' : 'Delete note',
                            style: AppTextStyles.smBold.copyWith(color: AppColors.destructive),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: AppColors.elevatedSurface,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: TextField(
                            controller: _replyController,
                            style: AppTextStyles.smRegular,
                            decoration: InputDecoration(
                              hintText: 'Send message to ${widget.author.username}...',
                              hintStyle: AppTextStyles.smMuted,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                            ),
                            onSubmitted: (_) => _sendReply(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: _sendReply,
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: AppColors.instagramBlue,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Center(
                            child: _isSending
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Send',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fallbackArt() {
    return Container(
      width: 44,
      height: 44,
      color: AppColors.elevatedSurface,
      child: Icon(Icons.music_note_rounded, color: AppColors.mutedText),
    );
  }
}
