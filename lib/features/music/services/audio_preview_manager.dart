import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import '../models/song_model.dart';
import 'lyrics_service.dart';
import 'stream_resolver_service.dart';

/// Global singleton audio preview & synchronized lyric tracker powered by Sine's
/// StreamResolverService + LyricsService for Notes, Stories, Posts, Profile Songs & DMs.
class AudioPreviewManager extends ChangeNotifier {
  static final AudioPreviewManager instance = AudioPreviewManager._();

  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<PlayerState>? _stateSub;

  int _requestId = 0;
  bool _isLoopSeeking = false;

  Song? _currentSong;
  String? _activeContextId;
  bool _isLoading = false;
  bool _isPlaying = false;
  bool _isLoadingLyrics = false;
  int _clipStartMs = 0;
  int _clipDurationMs = 30000;
  bool _loopClip = true;
  LyricsResult _lyrics = LyricsResult.empty;
  String? _error;

  final ValueNotifier<Duration> positionNotifier = ValueNotifier(Duration.zero);
  final ValueNotifier<int> activeLyricIndexNotifier = ValueNotifier(-1);

  AudioPreviewManager._() {
    _posSub = _player.positionStream.listen(
      (pos) {
        positionNotifier.value = pos;
        if (_loopClip && _clipDurationMs > 0 && _isPlaying && !_isLoopSeeking) {
          final clipEnd = Duration(milliseconds: _clipStartMs + _clipDurationMs);
          if (pos >= clipEnd) {
            _loopSeekToStart();
          }
        }
        if (_lyrics.hasSynced && _lyrics.syncedLyrics.isNotEmpty) {
          final idx = LyricsService.activeLineIndex(_lyrics.syncedLyrics, pos);
          if (idx != activeLyricIndexNotifier.value) {
            activeLyricIndexNotifier.value = idx;
          }
        }
      },
      onError: (_) {},
    );

    _stateSub = _player.playerStateStream.listen(
      (state) {
        final playing = state.playing && state.processingState != ProcessingState.completed;
        if (playing != _isPlaying) {
          _isPlaying = playing;
          notifyListeners();
        }
        if (state.processingState == ProcessingState.completed && _loopClip && !_isLoopSeeking) {
          _loopSeekToStart(andPlay: true);
        }
      },
      onError: (_) {},
    );
  }

  Duration _clampedStartPosition() {
    final actualDur = _player.duration;
    if (actualDur != null && actualDur.inMilliseconds > 0) {
      if (_clipStartMs >= actualDur.inMilliseconds - 500) {
        return Duration.zero;
      }
    }
    return Duration(milliseconds: _clipStartMs.clamp(0, 1 << 30));
  }

  Future<void> _loopSeekToStart({bool andPlay = false}) async {
    if (_isLoopSeeking) return;
    _isLoopSeeking = true;
    try {
      final target = _clampedStartPosition();
      await _player.seek(target);
      positionNotifier.value = target;
      if (andPlay) {
        unawaited(_player.play().catchError((_) {}));
      }
    } catch (_) {
    } finally {
      _isLoopSeeking = false;
    }
  }

  Song? get currentSong => _currentSong;
  String? get activeContextId => _activeContextId;
  bool get isLoading => _isLoading;
  bool get isPlaying => _isPlaying;
  bool get isLoadingLyrics => _isLoadingLyrics;
  LyricsResult get lyrics => _lyrics;
  int get clipStartMs => _clipStartMs;
  int get clipDurationMs => _clipDurationMs;
  String? get error => _error;
  Duration get duration => _player.duration ?? _currentSong?.duration ?? const Duration(minutes: 3);

  bool isPlayingContext(String contextId) => _activeContextId == contextId && _isPlaying;
  bool isLoadingContext(String contextId) => _activeContextId == contextId && _isLoading;

  Future<void> playSong(
    Song song, {
    required String contextId,
    int clipStartMs = 0,
    int clipDurationMs = 30000,
    bool loopClip = true,
    bool loadLyrics = true,
  }) async {
    // Toggle pause/resume if tapping the exact same loaded track without errors.
    if (_activeContextId == contextId &&
        _currentSong?.id == song.id &&
        !_isLoading &&
        _error == null &&
        _player.processingState != ProcessingState.idle) {
      if (_isPlaying) {
        await pause();
        return;
      } else {
        await resume();
        return;
      }
    }

    final reqId = ++_requestId;
    _activeContextId = contextId;
    _currentSong = song;
    _clipStartMs = clipStartMs < 0 ? 0 : clipStartMs;
    _clipDurationMs = clipDurationMs < 0 ? 0 : clipDurationMs;
    _loopClip = loopClip;
    _isLoading = true;
    _isPlaying = false;
    _error = null;
    _lyrics = LyricsResult.empty;
    activeLyricIndexNotifier.value = -1;
    positionNotifier.value = Duration(milliseconds: _clipStartMs);
    notifyListeners();

    if (loadLyrics) {
      unawaited(_loadLyricsFor(song, reqId));
    }

    try {
      await _player.stop().catchError((_) {});
      if (reqId != _requestId) return;

      final candidates = await StreamResolverService.resolvePlayableStreamCandidates(song);
      if (reqId != _requestId) return;

      if (candidates.isEmpty) {
        _error = 'Audio stream unavailable';
        _isLoading = false;
        notifyListeners();
        return;
      }

      bool started = false;
      for (final url in candidates) {
        if (reqId != _requestId) return;
        try {
          await _player.setUrl(url).timeout(const Duration(seconds: 9));
          if (reqId != _requestId) return;

          final startPos = _clampedStartPosition();
          if (startPos > Duration.zero) {
            await _player.seek(startPos);
            if (reqId != _requestId) return;
            positionNotifier.value = startPos;
          }

          // IMPORTANT: In just_audio, _player.play() resolves only when playback
          // stops/pauses/completes — NEVER await it here or _isLoading stays true!
          _isLoading = false;
          _isPlaying = true;
          notifyListeners();
          unawaited(_player.play().catchError((e) {
            debugPrint('[AudioPreviewManager] Play error: $e');
          }));
          started = true;
          break;
        } catch (e) {
          debugPrint('[AudioPreviewManager] Candidate failed: $e');
          await _player.stop().catchError((_) {});
          continue;
        }
      }

      if (!started && reqId == _requestId) {
        final cacheKey = song.id.isNotEmpty ? song.id : '${song.title}_${song.artist}';
        StreamResolverService.invalidateCache(cacheKey);
        _error = 'Could not stream audio. Tap play to retry.';
        _isLoading = false;
        _isPlaying = false;
        notifyListeners();
      }
    } catch (e) {
      if (reqId == _requestId) {
        _error = 'Playback error. Tap play to retry.';
        _isLoading = false;
        _isPlaying = false;
        notifyListeners();
      }
    }
  }

  Future<void> _loadLyricsFor(Song song, int reqId) async {
    _isLoadingLyrics = true;
    notifyListeners();
    try {
      final res = await LyricsService.fetchLyrics(
        song.title,
        song.artist,
        trackDuration: song.duration,
      );
      if (reqId == _requestId && _currentSong?.id == song.id) {
        _lyrics = res;
        final idx = LyricsService.activeLineIndex(res.syncedLyrics, positionNotifier.value);
        activeLyricIndexNotifier.value = idx;
      }
    } catch (_) {
    } finally {
      if (reqId == _requestId && _currentSong?.id == song.id) {
        _isLoadingLyrics = false;
        notifyListeners();
      }
    }
  }

  Future<void> seek(Duration position) async {
    try {
      await _player.seek(position);
      positionNotifier.value = position;
      if (_lyrics.hasSynced) {
        activeLyricIndexNotifier.value = LyricsService.activeLineIndex(_lyrics.syncedLyrics, position);
      }
    } catch (_) {}
  }

  void updateClipWindow(int clipStartMs, {int clipDurationMs = 30000}) {
    _clipStartMs = clipStartMs < 0 ? 0 : clipStartMs;
    _clipDurationMs = clipDurationMs < 0 ? 0 : clipDurationMs;
    seek(_clampedStartPosition());
    notifyListeners();
  }

  Future<void> pause() async {
    try {
      await _player.pause();
      _isPlaying = false;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> resume() async {
    try {
      if (_player.processingState == ProcessingState.completed) {
        final start = _clampedStartPosition();
        await _player.seek(start);
        positionNotifier.value = start;
      }
      _isPlaying = true;
      notifyListeners();
      unawaited(_player.play().catchError((_) {}));
    } catch (_) {}
  }

  Future<void> stop() async {
    _requestId++;
    try {
      await _player.stop();
    } catch (_) {}
    _isPlaying = false;
    _isLoading = false;
    _isLoadingLyrics = false;
    _activeContextId = null;
    _currentSong = null;
    _error = null;
    _lyrics = LyricsResult.empty;
    activeLyricIndexNotifier.value = -1;
    positionNotifier.value = Duration.zero;
    notifyListeners();
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _stateSub?.cancel();
    positionNotifier.dispose();
    activeLyricIndexNotifier.dispose();
    _player.dispose();
    super.dispose();
  }
}
