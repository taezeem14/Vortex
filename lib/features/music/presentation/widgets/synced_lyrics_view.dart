import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../models/song_model.dart';
import '../../services/audio_preview_manager.dart';
import '../../services/lyrics_service.dart';

/// Synchronized Lyrics View ported from Sine (https://github.com/taezeem14/Sine),
/// styled natively for Instagram Notes, Stories, Posts, Reels, Profile Music & DMs.
class SyncedLyricsView extends StatefulWidget {
  final Song song;
  final bool compact;
  final Color accentColor;
  final VoidCallback? onShareLyric;

  const SyncedLyricsView({
    super.key,
    required this.song,
    this.compact = false,
    this.accentColor = const Color(0xFF0095F6),
    this.onShareLyric,
  });

  @override
  State<SyncedLyricsView> createState() => _SyncedLyricsViewState();
}

class _SyncedLyricsViewState extends State<SyncedLyricsView> {
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _lineKeys = {};
  final AudioPreviewManager _audio = AudioPreviewManager.instance;

  int _lastIndex = -1;
  bool _userScrolling = false;
  Timer? _userScrollTimer;
  bool _karaokeMode = true;
  bool _showTranslation = false;
  bool _showRomanization = false;
  bool _isTranslating = false;
  bool _isRomanizing = false;
  List<LyricLine>? _enhancedLines;

  @override
  void initState() {
    super.initState();
    _audio.addListener(_onAudioChanged);
  }

  @override
  void didUpdateWidget(covariant SyncedLyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.song.id != widget.song.id) {
      _enhancedLines = null;
      _lineKeys.clear();
      _lastIndex = -1;
      _showTranslation = false;
      _showRomanization = false;
      _isTranslating = false;
      _isRomanizing = false;
      _userScrolling = false;
    }
  }

  @override
  void dispose() {
    _audio.removeListener(_onAudioChanged);
    _userScrollTimer?.cancel();
    _scrollController.dispose();
    _lineKeys.clear();
    super.dispose();
  }

  void _onAudioChanged() {
    if (mounted) setState(() {});
  }

  void _scrollToIndex(int index, int totalLines) {
    if (!_scrollController.hasClients ||
        !_scrollController.position.hasContentDimensions ||
        _userScrolling ||
        index < 0 ||
        index >= totalLines) {
      return;
    }

    final keyContext = _lineKeys[index]?.currentContext;
    if (keyContext != null && keyContext.mounted) {
      Scrollable.ensureVisible(
        keyContext,
        alignment: 0.45,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
      return;
    }

    final maxScroll = _scrollController.position.maxScrollExtent;
    final ratio = totalLines > 1 ? (index / (totalLines - 1)) : 0.0;
    _scrollController.animateTo(
      (ratio * maxScroll).clamp(0.0, maxScroll),
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _toggleTranslation(List<LyricLine> sourceLines) async {
    if (_isTranslating) return;
    setState(() => _showTranslation = !_showTranslation);
    if (_showTranslation && (_enhancedLines == null || !_enhancedLines!.any((l) => l.translation != null))) {
      final songId = widget.song.id;
      setState(() => _isTranslating = true);
      final translated = await LyricsService.translateLyrics(_enhancedLines ?? sourceLines);
      if (mounted && widget.song.id == songId) {
        setState(() {
          _enhancedLines = translated;
          _isTranslating = false;
        });
      }
    }
  }

  Future<void> _toggleRomanization(List<LyricLine> sourceLines) async {
    if (_isRomanizing) return;
    setState(() => _showRomanization = !_showRomanization);
    if (_showRomanization && (_enhancedLines == null || !_enhancedLines!.any((l) => l.romanization != null))) {
      final songId = widget.song.id;
      setState(() => _isRomanizing = true);
      final romanized = await LyricsService.romanizeLyrics(_enhancedLines ?? sourceLines);
      if (mounted && widget.song.id == songId) {
        setState(() {
          _enhancedLines = romanized;
          _isRomanizing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCurrentTrack = _audio.currentSong?.id == widget.song.id;
    if (!isCurrentTrack || _audio.isLoadingLyrics) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2, color: widget.accentColor),
              ),
              const SizedBox(height: 12),
              Text(
                'Loading synced lyrics for ${widget.song.title}...',
                style: const TextStyle(color: Color(0xFFA8A8A8), fontSize: 13),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      );
    }

    final result = _audio.lyrics;
    final synced = _enhancedLines ?? result.syncedLyrics;

    if (result.hasSynced && synced.isNotEmpty) {
      return Column(
        children: [
          if (!widget.compact)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _LyricChip(
                      icon: PhosphorIcons.microphoneStage(),
                      label: 'Karaoke',
                      active: _karaokeMode,
                      accent: widget.accentColor,
                      onTap: () => setState(() => _karaokeMode = !_karaokeMode),
                    ),
                    const SizedBox(width: 6),
                    _LyricChip(
                      icon: PhosphorIcons.translate(),
                      label: _isTranslating ? '...' : 'Translate',
                      active: _showTranslation,
                      accent: widget.accentColor,
                      onTap: () => _toggleTranslation(result.syncedLyrics),
                    ),
                    const SizedBox(width: 6),
                    _LyricChip(
                      icon: PhosphorIcons.textAa(),
                      label: _isRomanizing ? '...' : 'Romaji',
                      active: _showRomanization,
                      accent: widget.accentColor,
                      onTap: () => _toggleRomanization(result.syncedLyrics),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: ValueListenableBuilder<int>(
              valueListenable: _audio.activeLyricIndexNotifier,
              builder: (context, activeIdx, _) {
                if (activeIdx != _lastIndex && activeIdx >= 0) {
                  _lastIndex = activeIdx;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _scrollToIndex(activeIdx, synced.length);
                  });
                }

                return NotificationListener<UserScrollNotification>(
                  onNotification: (notif) {
                    if (notif.direction != ScrollDirection.idle) {
                      _userScrolling = true;
                      _userScrollTimer?.cancel();
                    } else {
                      _userScrollTimer?.cancel();
                      _userScrollTimer = Timer(const Duration(seconds: 3), () {
                        if (mounted) _userScrolling = false;
                      });
                    }
                    return false;
                  },
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: EdgeInsets.symmetric(
                      horizontal: widget.compact ? 12 : 20,
                      vertical: widget.compact ? 24 : 60,
                    ),
                    itemCount: synced.length,
                    itemBuilder: (context, index) {
                      final line = synced[index];
                      final isActive = index == activeIdx;
                      if (line.text.trim().isEmpty) return const SizedBox(height: 12);

                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          _audio.seek(line.timestamp);
                          _userScrolling = false;
                          _scrollToIndex(index, synced.length);
                        },
                        onLongPress: () {
                          HapticFeedback.mediumImpact();
                          Clipboard.setData(
                            ClipboardData(text: '"${line.text}" — ${widget.song.title} (${widget.song.artist})'),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Lyric copied!'),
                              duration: Duration(seconds: 1),
                            ),
                          );
                        },
                        child: AnimatedContainer(
                          key: _lineKeys.putIfAbsent(index, () => GlobalKey()),
                          duration: const Duration(milliseconds: 220),
                          margin: const EdgeInsets.symmetric(vertical: 5),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: isActive ? Colors.white.withValues(alpha: 0.12) : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_showRomanization &&
                                  line.romanization != null &&
                                  line.romanization!.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 3),
                                  child: Text(
                                    line.romanization!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: isActive ? Colors.white70 : Colors.white38,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ),
                              if (_karaokeMode && line.isWordSynced && isActive)
                                _KaraokeWordSweep(
                                  line: line,
                                  positionNotifier: _audio.positionNotifier,
                                  fontSize: widget.compact ? 17 : 20,
                                )
                              else
                                Text(
                                  line.text,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: isActive ? Colors.white : Colors.white.withValues(alpha: 0.42),
                                    fontSize: isActive ? (widget.compact ? 17 : 20) : (widget.compact ? 14 : 16),
                                    fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                                    height: 1.4,
                                  ),
                                ),
                              if (_showTranslation &&
                                  line.translation != null &&
                                  line.translation!.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    line.translation!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: isActive ? const Color(0xFFB3E5FC) : Colors.white38,
                                      fontSize: 12.5,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      );
    }

    if (result.plainLyrics.trim().isNotEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Text(
          result.plainLyrics,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            height: 1.8,
            fontWeight: FontWeight.w500,
          ),
        ),
      );
    }

    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.music_note_rounded, color: Colors.white38, size: 32),
            SizedBox(height: 8),
            Text(
              'No synced lyrics available for this track',
              style: TextStyle(color: Colors.white54, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact Instagram Story / Note live floating 2-line synchronized lyrics widget
class LiveStoryLyricsOverlay extends StatelessWidget {
  final Song song;

  const LiveStoryLyricsOverlay({super.key, required this.song});

  @override
  Widget build(BuildContext context) {
    final audio = AudioPreviewManager.instance;
    return AnimatedBuilder(
      animation: audio,
      builder: (context, _) {
        if (audio.currentSong?.id != song.id) return const SizedBox.shrink();
        final lines = audio.lyrics.syncedLyrics;
        if (lines.isEmpty) return const SizedBox.shrink();

        return ValueListenableBuilder<int>(
          valueListenable: audio.activeLyricIndexNotifier,
          builder: (context, activeIdx, _) {
            final idx = activeIdx >= 0 && activeIdx < lines.length ? activeIdx : 0;
            final currentText = lines[idx].text.trim();
            final nextText = (idx + 1 < lines.length) ? lines[idx + 1].text.trim() : '';

            if (currentText.isEmpty) return const SizedBox.shrink();

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              margin: const EdgeInsets.symmetric(horizontal: 24),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: Text(
                      currentText,
                      key: ValueKey('lyric_$idx'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                        shadows: [Shadow(color: Colors.black87, blurRadius: 10)],
                      ),
                    ),
                  ),
                  if (nextText.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      nextText,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.55),
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _LyricChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final Color accent;
  final VoidCallback onTap;

  const _LyricChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? accent.withValues(alpha: 0.25) : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: active ? accent : Colors.white24, width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: active ? Colors.white : Colors.white70),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: active ? Colors.white : Colors.white70,
                fontSize: 11.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KaraokeWordSweep extends StatelessWidget {
  final LyricLine line;
  final ValueListenable<Duration> positionNotifier;
  final double fontSize;

  const _KaraokeWordSweep({
    required this.line,
    required this.positionNotifier,
    this.fontSize = 20,
  });

  @override
  Widget build(BuildContext context) {
    final activeStyle = TextStyle(
      color: Colors.white,
      fontSize: fontSize,
      fontWeight: FontWeight.w800,
      height: 1.4,
    );
    final inactiveStyle = TextStyle(
      color: const Color(0x66FFFFFF),
      fontSize: fontSize,
      fontWeight: FontWeight.w800,
      height: 1.4,
    );

    return ValueListenableBuilder<Duration>(
      valueListenable: positionNotifier,
      builder: (context, currentPos, _) {
        final curMs = currentPos.inMilliseconds;
        return Wrap(
          alignment: WrapAlignment.center,
          children: line.words.map((word) {
            final startMs = word.timestamp.inMilliseconds;
            final durMs = word.duration.inMilliseconds;
            final effectiveStart = startMs;
            final totalSpan = durMs > 0 ? durMs : 350;

            double progress = 0.0;
            if (curMs >= effectiveStart + totalSpan) {
              progress = 1.0;
            } else if (curMs > effectiveStart && totalSpan > 0) {
              progress = ((curMs - effectiveStart) / totalSpan).clamp(0.0, 1.0);
            }

            if (progress <= 0.0) return Text(word.text, style: inactiveStyle);
            if (progress >= 1.0) return Text(word.text, style: activeStyle);

            return ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (bounds) => LinearGradient(
                stops: [progress, (progress + 0.08).clamp(0.0, 1.0)],
                colors: const [Colors.white, Color(0x66FFFFFF)],
              ).createShader(bounds),
              child: Text(word.text, style: activeStyle),
            );
          }).toList(),
        );
      },
    );
  }
}
