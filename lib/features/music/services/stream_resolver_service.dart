import 'dart:async';
import '../models/song_model.dart';
import 'music_log_service.dart';
import 'youtube_cipher_service.dart';
import 'youtube_music_service.dart';

/// Stream Resolver ported from Sine (https://github.com/taezeem14/Sine):
/// Resolves YouTube tracks, Piped proxies, or title+artist searches into directly playable audio URLs.
class StreamResolverService {
  static const int _maxCacheEntries = 100;
  static final Map<String, ({List<String> streams, DateTime cachedAt})> _resolvedCache = {};
  static final Map<String, Future<List<String>>> _inFlightResolutions = {};

  static void _cacheStreams(String key, List<String> streams) {
    if (!_resolvedCache.containsKey(key) && _resolvedCache.length >= _maxCacheEntries) {
      _resolvedCache.remove(_resolvedCache.keys.first);
    }
    _resolvedCache[key] = (streams: List<String>.from(streams), cachedAt: DateTime.now());
  }

  static void invalidateCache(String key) {
    _resolvedCache.remove(key);
    _inFlightResolutions.remove(key);
    YouTubeMusicService.invalidateCache(key);
    unawaited(YouTubeCipherService.forceRefreshConfigs());
  }

  static void clearAllCaches() {
    _resolvedCache.clear();
    _inFlightResolutions.clear();
  }

  static String cleanTitle(String raw) {
    return raw
        .replaceAll(
          RegExp(
            r'\((?:official|music|video|audio|lyrics|hd|4k|visualizer|remastered|lyric|prod\.|feat\.|ft\.).*?\)',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(
          RegExp(
            r'\[(?:official|music|video|audio|lyrics|hd|4k|visualizer|remastered|lyric|prod\.|feat\.|ft\.).*?\]',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r'[\-_|]', caseSensitive: false), ' ')
        .trim();
  }

  static Future<List<String>> resolvePlayableStreamCandidates(Song song) {
    final cacheKey = song.id.isNotEmpty ? song.id : '${song.title}_${song.artist}';
    final cached = _resolvedCache[cacheKey];
    if (cached != null &&
        cached.streams.isNotEmpty &&
        DateTime.now().difference(cached.cachedAt).inMinutes < 30) {
      return Future.value(List<String>.from(cached.streams));
    }

    if (_inFlightResolutions.containsKey(cacheKey)) {
      return _inFlightResolutions[cacheKey]!;
    }

    final future = _resolveCandidatesInternal(song, cacheKey)
        .timeout(const Duration(seconds: 25), onTimeout: () => <String>[]);
    _inFlightResolutions[cacheKey] = future;
    return future.whenComplete(() {
      if (identical(_inFlightResolutions[cacheKey], future)) {
        _inFlightResolutions.remove(cacheKey);
      }
    });
  }

  static Future<List<String>> _resolveCandidatesInternal(Song song, String cacheKey) async {
    final s = song.streamUrl;

    // 1. Direct non-YouTube audio URL (skip expired googlevideo URLs so they re-resolve cleanly)
    if (s.startsWith('https://') || s.startsWith('http://')) {
      final uri = Uri.tryParse(s);
      final host = uri?.host.toLowerCase() ?? '';
      final isYouTubeUrl = host.contains('youtube.com') || host.contains('youtu.be');
      final isGoogleVideo = host.contains('googlevideo.com');
      bool isExpiredGoogleVideo = false;
      if (isGoogleVideo) {
        final expireSec = int.tryParse(uri?.queryParameters['expire'] ?? '');
        final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        isExpiredGoogleVideo = expireSec == null || expireSec <= nowSec + 300;
      }
      if (!isYouTubeUrl &&
          !isExpiredGoogleVideo &&
          (s.contains('.mp3') ||
              s.contains('.m4a') ||
              s.contains('.aac') ||
              s.contains('.opus') ||
              s.contains('.ogg') ||
              s.contains('.webm') ||
              isGoogleVideo)) {
        _cacheStreams(cacheKey, [s]);
        return [s];
      }
    }

    // 2. Extract YouTube video ID
    String? videoId;
    if (song.id.startsWith('yt_')) {
      videoId = song.id.replaceFirst('yt_', '').trim();
    } else if (s.contains('youtube.com') || s.contains('youtu.be')) {
      videoId = YouTubeMusicService.extractVideoId(s);
    } else if (RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(song.id)) {
      videoId = song.id;
    }

    if (videoId != null && videoId.isNotEmpty) {
      try {
        final streams = await YouTubeMusicService.getAudioStreamUrls(videoId);
        if (streams.isNotEmpty) {
          _cacheStreams(cacheKey, streams);
          return List<String>.from(streams);
        }
      } catch (e) {
        MusicLogService.w('StreamResolver', 'Direct extraction error for $videoId: $e');
      }
    }

    // 3. Dynamic YouTube search by title + artist
    try {
      final cleanT = cleanTitle(song.title);
      final cleanA =
          song.artist != 'Unknown Artist' && song.artist.isNotEmpty ? song.artist.trim() : '';
      var query = cleanA.isNotEmpty ? '$cleanT $cleanA' : cleanT;
      if (query.trim().isEmpty) query = song.title.trim().isNotEmpty ? song.title.trim() : 'music';

      final searchMatches = await YouTubeMusicService.searchYouTube(query, limit: 3);
      if (searchMatches.isNotEmpty) {
        final match = searchMatches.first;
        final matchVideoId = match.id.replaceFirst('yt_', '').trim();
        if (matchVideoId.isNotEmpty) {
          final streams = await YouTubeMusicService.getAudioStreamUrls(matchVideoId);
          if (streams.isNotEmpty) {
            _cacheStreams(cacheKey, streams);
            return List<String>.from(streams);
          }
        }
      }
    } catch (e) {
      MusicLogService.w('StreamResolver', 'Dynamic search error for "${song.title}": $e');
    }

    return [];
  }
}
