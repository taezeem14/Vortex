import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../models/song_model.dart';
import '../../services/audio_preview_manager.dart';
import 'synced_lyrics_view.dart';

/// Instagram-style Audio & Live Synchronized Lyrics sheet powered by Sine.
class AudioLyricsSheet extends StatefulWidget {
  final Song song;
  final int clipStartMs;
  final int clipDurationMs;
  final bool loopFullSong;

  const AudioLyricsSheet({
    super.key,
    required this.song,
    this.clipStartMs = 0,
    this.clipDurationMs = 30000,
    this.loopFullSong = true,
  });

  static Future<void> show(
    BuildContext context, {
    required Song song,
    int clipStartMs = 0,
    int clipDurationMs = 30000,
    bool loopFullSong = true,
  }) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AudioLyricsSheet(
        song: song,
        clipStartMs: clipStartMs,
        clipDurationMs: clipDurationMs,
        loopFullSong: loopFullSong,
      ),
    );
  }

  @override
  State<AudioLyricsSheet> createState() => _AudioLyricsSheetState();
}

class _AudioLyricsSheetState extends State<AudioLyricsSheet> {
  final AudioPreviewManager _audio = AudioPreviewManager.instance;
  late final String _ctxId;
  double? _dragRatio;

  @override
  void initState() {
    super.initState();
    _ctxId = 'audio_sheet_${widget.song.id}_${widget.song.title}';
    _audio.addListener(_refresh);
    _startPlayback();
  }

  void _startPlayback() {
    _audio.playSong(
      widget.song,
      contextId: _ctxId,
      clipStartMs: widget.clipStartMs,
      clipDurationMs: widget.loopFullSong ? 0 : widget.clipDurationMs,
      loopClip: true,
      loadLyrics: true,
    );
  }

  @override
  void dispose() {
    _audio.removeListener(_refresh);
    if (_audio.activeContextId == _ctxId) {
      _audio.stop();
    }
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final isPlaying = _audio.isPlayingContext(_ctxId);
    final isLoading = _audio.isLoadingContext(_ctxId);
    final errorMsg = _audio.activeContextId == _ctxId ? _audio.error : null;

    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF1A1A1A), Color(0xFF000000)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Song Header
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 12, 12),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: widget.song.artworkUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: widget.song.artworkUrl,
                          width: 54,
                          height: 54,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => _artFallback(),
                        )
                      : _artFallback(),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.song.title,
                        style: AppTextStyles.baseBold.copyWith(color: Colors.white),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.song.artist,
                        style: AppTextStyles.smMuted,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
                            _startPlayback();
                          }
                        },
                  icon: isLoading
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Icon(
                          isPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled,
                          color: Colors.white,
                          size: 42,
                        ),
                ),
                IconButton(
                  icon: Icon(PhosphorIcons.x(), color: Colors.white70, size: 22),
                  onPressed: () {
                    if (_audio.activeContextId == _ctxId) {
                      _audio.stop();
                    }
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
          ),
          if (errorMsg != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.redAccent, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        errorMsg,
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ),
                    TextButton(
                      onPressed: _startPlayback,
                      child: const Text('Retry', style: TextStyle(color: AppColors.instagramBlue)),
                    ),
                  ],
                ),
              ),
            ),
          // Scrubber (only seeks on drag end to avoid ExoPlayer seek storms)
          ValueListenableBuilder<Duration>(
            valueListenable: _audio.positionNotifier,
            builder: (context, pos, _) {
              final dur = _audio.duration.inMilliseconds > 0
                  ? _audio.duration
                  : const Duration(minutes: 3);
              final liveRatio = (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0);
              final displayRatio = _dragRatio ?? liveRatio;
              final displayPos = _dragRatio != null
                  ? Duration(milliseconds: (_dragRatio! * dur.inMilliseconds).round())
                  : pos;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Column(
                  children: [
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 3,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                        activeTrackColor: AppColors.instagramBlue,
                        inactiveTrackColor: Colors.white24,
                        thumbColor: Colors.white,
                      ),
                      child: Slider(
                        value: displayRatio,
                        onChanged: (v) => setState(() => _dragRatio = v),
                        onChangeEnd: (v) {
                          setState(() => _dragRatio = null);
                          _audio.seek(Duration(milliseconds: (v * dur.inMilliseconds).round()));
                        },
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_fmt(displayPos), style: const TextStyle(color: Colors.white54, fontSize: 11)),
                        Text(_fmt(dur), style: const TextStyle(color: Colors.white54, fontSize: 11)),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          // Synchronized Lyrics View powered by Sine
          Expanded(
            child: SyncedLyricsView(song: widget.song),
          ),
        ],
      ),
    );
  }

  Widget _artFallback() {
    return Container(
      width: 54,
      height: 54,
      color: const Color(0xFF262626),
      child: const Icon(Icons.music_note_rounded, color: Colors.white54),
    );
  }
}
