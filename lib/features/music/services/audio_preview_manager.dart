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
    _posSub = _player.positionStream.listen((pos) {
      positionNotifier.value = pos;
      if (_loopClip && _clipDurationMs > 0) {
        final clipEnd = Duration(milliseconds: _clipStartMs + _clipDurationMs);
        if (pos >= clipEnd) {
          _player.seek(Duration(milliseconds: _clipStartMs));
        }
      }
      if (_lyrics.hasSynced && _lyrics.syncedLyrics.isNotEmpty) {
        final idx = LyricsService.activeLineIndex(_lyrics.syncedLyrics, pos);
        if (idx != activeLyricIndexNotifier.value) {
          activeLyricIndexNotifier.value = idx;
        }
      }
    });

    _stateSub = _player.playerStateStream.listen((state) {
      final playing = state.playing && state.processingState != ProcessingState.completed;
      if (playing != _isPlaying) {
        _isPlaying = playing;
        notifyListeners();
      }
      if (state.processingState == ProcessingState.completed && _loopClip) {
        _player.seek(Duration(milliseconds: _clipStartMs));
        _player.play();
      }
    });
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
    // Toggle pause if tapping same active track
    if (_activeContextId == contextId && _currentSong?.id == song.id && !_isLoading) {
      if (_isPlaying) {
        await pause();
        return;
      } else {
        await resume();
        return;
      }
    }

    _activeContextId = contextId;
    _currentSong = song;
    _clipStartMs = clipStartMs;
    _clipDurationMs = clipDurationMs;
    _loopClip = loopClip;
    _isLoading = true;
    _error = null;
    _lyrics = LyricsResult.empty;
    activeLyricIndexNotifier.value = -1;
    positionNotifier.value = Duration(milliseconds: clipStartMs);
    notifyListeners();

    if (loadLyrics) {
      unawaited(_loadLyricsFor(song));
    }

    try {
      await _player.stop();
      final candidates = await StreamResolverService.resolvePlayableStreamCandidates(song);
      if (_activeContextId != contextId) return; // Superseded by another play call

      if (candidates.isEmpty) {
        _error = 'Audio stream unavailable';
        _isLoading = false;
        notifyListeners();
        return;
      }

      bool started = false;
      for (final url in candidates) {
        if (_activeContextId != contextId) return;
        try {
          await _player.setUrl(url).timeout(const Duration(seconds: 8));
          if (clipStartMs > 0) {
            await _player.seek(Duration(milliseconds: clipStartMs));
          }
          await _player.play();
          started = true;
          break;
        } catch (e) {
          debugPrint('[AudioPreviewManager] Candidate failed: $e');
          continue;
        }
      }

      if (!started) {
        _error = 'Could not stream audio';
      }
    } catch (e) {
      _error = 'Playback error: $e';
    } finally {
      if (_activeContextId == contextId) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> _loadLyricsFor(Song song) async {
    _isLoadingLyrics = true;
    notifyListeners();
    try {
      final res = await LyricsService.fetchLyrics(
        song.title,
        song.artist,
        trackDuration: song.duration,
      );
      if (_currentSong?.id == song.id) {
        _lyrics = res;
        final idx = LyricsService.activeLineIndex(res.syncedLyrics, positionNotifier.value);
        activeLyricIndexNotifier.value = idx;
      }
    } catch (_) {
    } finally {
      if (_currentSong?.id == song.id) {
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
    _clipStartMs = clipStartMs;
    _clipDurationMs = clipDurationMs;
    seek(Duration(milliseconds: clipStartMs));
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
      await _player.play();
      _isPlaying = true;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> stop() async {
    try {
      await _player.stop();
    } catch (_) {}
    _isPlaying = false;
    _isLoading = false;
    _activeContextId = null;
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
