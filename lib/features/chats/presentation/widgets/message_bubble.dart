import 'dart:async';
import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/datetime_extensions.dart';
import '../../../../core/utils/image_utils.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../music/models/song_model.dart';
import '../../../music/presentation/widgets/audio_lyrics_sheet.dart';
import '../../models/message_model.dart';
import 'message_status_icon.dart';

/// Authentic Instagram DM Message Bubble:
/// Purple-to-blue gradient sent pills (customizable via Chat Theme),
/// double-tap to ❤️ react, Sine playable Music Card bubbles, voice speed toggle, and reactions!
class MessageBubble extends ConsumerWidget {
  final MessageModel message;
  final bool isMe;
  final String themeKey;
  final VoidCallback? onSwipeToReply;
  final Function(String emoji)? onReactionSelected;
  final VoidCallback? onDelete;
  final VoidCallback? onEdit;
  final VoidCallback? onPin;
  final VoidCallback? onUnpin;

  static const List<String> quickReactions = ['❤️', '😂', '😮', '😢', '😡', '👍'];

  const MessageBubble({
    super.key,
    required this.message,
    required this.isMe,
    this.themeKey = 'default',
    this.onSwipeToReply,
    this.onReactionSelected,
    this.onDelete,
    this.onEdit,
    this.onPin,
    this.onUnpin,
  });

  void _showContextMenu(BuildContext context, WidgetRef ref) {
    if (message.isDeleted || message.status == 'sending') return;
    final currentUser = ref.read(currentUserDocProvider).value;
    final isOwnerOrAdmin = currentUser != null &&
        (currentUser.username.toLowerCase() == 'taezeem' || currentUser.isAdmin);
    final currentUserId = ref.read(authStateProvider).value?.uid ?? '';

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.secondaryBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: quickReactions.map((emoji) {
                    final selected = message.hasUserReacted(currentUserId, emoji);
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onReactionSelected?.call(emoji);
                        Navigator.pop(context);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: selected ? AppColors.elevatedSurface : Colors.transparent,
                        ),
                        child: Text(emoji, style: TextStyle(fontSize: selected ? 30 : 26)),
                      ),
                    );
                  }).toList(),
                ),
              ),
              Divider(color: AppColors.borderDivider, height: 0.5),
              if (onSwipeToReply != null)
                ListTile(
                  leading: Icon(PhosphorIcons.arrowBendUpLeft(), color: AppColors.primaryText),
                  title: Text('Reply', style: AppTextStyles.baseRegular),
                  onTap: () {
                    Navigator.pop(context);
                    onSwipeToReply?.call();
                  },
                ),
              if (message.text != null && message.text!.isNotEmpty)
                ListTile(
                  leading: Icon(PhosphorIcons.copy(), color: AppColors.primaryText),
                  title: Text('Copy', style: AppTextStyles.baseRegular),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: message.text!));
                    Navigator.pop(context);
                  },
                ),
              if ((message.isPinned && onUnpin != null) || (!message.isPinned && onPin != null))
                ListTile(
                  leading: Icon(PhosphorIcons.pushPin(), color: AppColors.primaryText),
                  title: Text(message.isPinned ? 'Unpin' : 'Pin', style: AppTextStyles.baseRegular),
                  onTap: () {
                    Navigator.pop(context);
                    if (message.isPinned) {
                      onUnpin?.call();
                    } else {
                      onPin?.call();
                    }
                  },
                ),
              if ((isMe || isOwnerOrAdmin) && onEdit != null && !message.isDeleted && message.mediaType == null)
                ListTile(
                  leading: Icon(PhosphorIcons.pencilSimple(), color: AppColors.primaryText),
                  title: Text('Edit', style: AppTextStyles.baseRegular),
                  onTap: () {
                    Navigator.pop(context);
                    onEdit?.call();
                  },
                ),
              if ((isMe || isOwnerOrAdmin) && onDelete != null)
                ListTile(
                  leading: Icon(PhosphorIcons.trash(), color: AppColors.destructive),
                  title: Text('Unsend', style: TextStyle(color: AppColors.destructive)),
                  onTap: () {
                    Navigator.pop(context);
                    onDelete?.call();
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMusicBubble(BuildContext context) {
    SelectedMusicClip? clip;
    try {
      if (message.mediaURL != null && message.mediaURL!.startsWith('{')) {
        clip = SelectedMusicClip.fromMap(jsonDecode(message.mediaURL!) as Map<String, dynamic>);
      }
    } catch (_) {}

    if (clip == null) {
      return Text(message.text ?? '🎵 Shared a song', style: const TextStyle(color: Colors.white));
    }

    return GestureDetector(
      onTap: () {
        AudioLyricsSheet.show(
          context,
          song: clip!.song,
          clipStartMs: clip.clipStartMs,
        );
      },
      child: Container(
        width: 230,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: clip.song.artworkUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: clip.song.artworkUrl,
                          width: 46,
                          height: 46,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => const Icon(Icons.music_note, color: Colors.white),
                        )
                      : const SizedBox(
                          width: 46,
                          height: 46,
                          child: Icon(Icons.music_note, color: Colors.white),
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        clip.song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        clip.song.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.play_circle_fill, color: Colors.white, size: 30),
              ],
            ),
            if (clip.lyricsSnippet != null && clip.lyricsSnippet!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '"${clip.lyricsSnippet!}"',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11.5,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
            const SizedBox(height: 6),
            const Text(
              'Tap for audio & synced lyrics',
              style: TextStyle(color: Colors.white54, fontSize: 10.5, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textColor = isMe ? Colors.white : AppColors.primaryText;
    final canInteract = !message.isDeleted && message.status != 'sending';

    return Dismissible(
      key: Key('msg-${message.messageId}'),
      direction: (canInteract && onSwipeToReply != null)
          ? DismissDirection.endToStart
          : DismissDirection.none,
      confirmDismiss: (_) async {
        onSwipeToReply?.call();
        return false;
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 18),
        child: Icon(PhosphorIcons.arrowBendUpLeft(), color: AppColors.mutedText, size: 22),
      ),
      child: GestureDetector(
        onLongPress: canInteract ? () => _showContextMenu(context, ref) : null,
        onDoubleTap: canInteract
            ? () {
                HapticFeedback.lightImpact();
                onReactionSelected?.call('❤️');
              }
            : null,
        child: Align(
          alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
          child: Column(
            crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.74),
                decoration: BoxDecoration(
                  gradient: isMe ? AppColors.getDmThemeGradient(themeKey) : null,
                  color: isMe ? null : AppColors.receivedBubble,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(22),
                    topRight: const Radius.circular(22),
                    bottomLeft: Radius.circular(isMe ? 22 : 6),
                    bottomRight: Radius.circular(isMe ? 6 : 22),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (message.replyTo != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Replied to a message',
                            style: TextStyle(color: textColor.withValues(alpha: 0.75), fontSize: 11),
                          ),
                        ),
                      if (message.mediaType == 'music')
                        _buildMusicBubble(context)
                      else if (message.mediaType == 'audio')
                        AudioPlayerWidget(mediaURL: message.mediaURL ?? '', isMe: isMe)
                      else if (message.mediaURL != null && message.mediaURL!.isNotEmpty) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: ImageUtils.buildUniversalImage(
                            message.mediaURL!,
                            fit: BoxFit.cover,
                            placeholder: (_, _) => Container(height: 180, color: Colors.black26),
                            errorWidget: (_, _, _) => const Icon(Icons.broken_image, color: Colors.white54),
                          ),
                        ),
                        if (message.text != null && message.text!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(message.text!, style: AppTextStyles.smRegular.copyWith(color: textColor)),
                        ],
                      ] else if (message.text != null && message.text!.isNotEmpty)
                        Text(
                          message.text!,
                          style: AppTextStyles.baseRegular.copyWith(
                            color: textColor,
                            fontSize: 14.5,
                            fontStyle: message.isDeleted ? FontStyle.italic : FontStyle.normal,
                          ),
                        ),
                      const SizedBox(height: 3),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (message.isPinned)
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Icon(
                                PhosphorIcons.pushPin(PhosphorIconsStyle.fill),
                                size: 10,
                                color: textColor.withValues(alpha: 0.7),
                              ),
                            ),
                          if (message.editedAt != null)
                            Text(
                              'edited · ',
                              style: TextStyle(color: textColor.withValues(alpha: 0.65), fontSize: 10),
                            ),
                          Text(
                            message.timestamp.toTimeOnly(),
                            style: TextStyle(color: textColor.withValues(alpha: 0.65), fontSize: 10),
                          ),
                          if (isMe) ...[
                            const SizedBox(width: 4),
                            MessageStatusIcon(status: message.status),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (message.reactions.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Wrap(
                    spacing: 4,
                    children: message.reactions.entries.map((entry) {
                      return GestureDetector(
                        onTap: () => onReactionSelected?.call(entry.key),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.elevatedSurface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.primaryBackground, width: 1.5),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(entry.key, style: const TextStyle(fontSize: 12.5)),
                              if (entry.value.length > 1) ...[
                                const SizedBox(width: 2),
                                Text('${entry.value.length}', style: AppTextStyles.xsBold.copyWith(fontSize: 10)),
                              ],
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class AudioPlayerWidget extends StatefulWidget {
  final String mediaURL;
  final bool isMe;

  const AudioPlayerWidget({super.key, required this.mediaURL, this.isMe = true});

  @override
  State<AudioPlayerWidget> createState() => _AudioPlayerWidgetState();
}

class _AudioPlayerWidgetState extends State<AudioPlayerWidget> {
  AudioPlayer? _audioPlayer;
  StreamSubscription<Duration?>? _durSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<PlayerState>? _stateSub;

  bool _isPlaying = false;
  bool _isLoading = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  bool _isInitialized = false;
  double _playbackSpeed = 1.0;

  Future<bool> _ensureInitialized() async {
    if (_isInitialized && _audioPlayer != null) return true;
    if (_isLoading) return false;
    setState(() => _isLoading = true);
    try {
      final player = AudioPlayer();
      _audioPlayer = player;
      await player.setUrl(widget.mediaURL);
      await player.setSpeed(_playbackSpeed);

      _durSub = player.durationStream.listen((d) {
        if (mounted && d != null) setState(() => _duration = d);
      }, onError: (_) {});

      _posSub = player.positionStream.listen((p) {
        if (mounted) setState(() => _position = p);
      }, onError: (_) {});

      _stateSub = player.playerStateStream.listen((state) {
        if (!mounted) return;
        if (state.processingState == ProcessingState.completed) {
          setState(() {
            _isPlaying = false;
            _position = Duration.zero;
          });
          player.seek(Duration.zero).catchError((_) {});
          player.pause().catchError((_) {});
        } else if (state.playing != _isPlaying) {
          setState(() => _isPlaying = state.playing);
        }
      }, onError: (_) {});

      _isInitialized = true;
      if (mounted) setState(() => _isLoading = false);
      return true;
    } catch (_) {
      await _disposePlayer();
      if (mounted) setState(() => _isLoading = false);
      return false;
    }
  }

  Future<void> _disposePlayer() async {
    await _durSub?.cancel();
    await _posSub?.cancel();
    await _stateSub?.cancel();
    _durSub = null;
    _posSub = null;
    _stateSub = null;
    await _audioPlayer?.dispose();
    _audioPlayer = null;
    _isInitialized = false;
  }

  @override
  void didUpdateWidget(covariant AudioPlayerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mediaURL != widget.mediaURL) {
      _disposePlayer();
      _isPlaying = false;
      _position = Duration.zero;
      _duration = Duration.zero;
    }
  }

  @override
  void dispose() {
    _durSub?.cancel();
    _posSub?.cancel();
    _stateSub?.cancel();
    _audioPlayer?.dispose();
    super.dispose();
  }

  void _toggleSpeed() async {
    final next = _playbackSpeed == 1.0 ? 1.5 : (_playbackSpeed == 1.5 ? 2.0 : 1.0);
    setState(() => _playbackSpeed = next);
    if (_isInitialized && _audioPlayer != null) {
      await _audioPlayer!.setSpeed(next).catchError((_) {});
    }
  }

  void _togglePlay() async {
    if (_isLoading) return;
    if (_isPlaying) {
      await _audioPlayer?.pause();
      if (mounted) setState(() => _isPlaying = false);
      return;
    }
    final ready = await _ensureInitialized();
    if (!ready || !mounted || _audioPlayer == null) return;
    setState(() => _isPlaying = true);
    unawaited(_audioPlayer!.play().catchError((_) {}));
  }

  String _fmt(Duration d) =>
      '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final fg = widget.isMe ? Colors.white : AppColors.primaryText;
    final ratio = _duration.inMilliseconds > 0
        ? (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: _togglePlay,
          child: CircleAvatar(
            radius: 17,
            backgroundColor: fg.withValues(alpha: 0.2),
            child: _isLoading
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                  )
                : Icon(_isPlaying ? Icons.pause : Icons.play_arrow, color: fg, size: 20),
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 120,
              height: 22,
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 2.5,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
                  activeTrackColor: fg,
                  inactiveTrackColor: fg.withValues(alpha: 0.3),
                  thumbColor: fg,
                ),
                child: Slider(
                  value: ratio,
                  onChanged: (v) {
                    if (_isInitialized && _audioPlayer != null) {
                      _audioPlayer!.seek(Duration(milliseconds: (v * _duration.inMilliseconds).round()));
                    }
                  },
                ),
              ),
            ),
            Text('${_fmt(_position)} / ${_fmt(_duration)}', style: TextStyle(color: fg.withValues(alpha: 0.75), fontSize: 10)),
          ],
        ),
        const SizedBox(width: 6),
        GestureDetector(
          onTap: _toggleSpeed,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: fg.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${_playbackSpeed == 1.0 ? '1' : _playbackSpeed == 2.0 ? '2' : '1.5'}x',
              style: TextStyle(color: fg, fontSize: 10, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}
