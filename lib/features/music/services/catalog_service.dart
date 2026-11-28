import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/song_model.dart';
import 'youtube_music_service.dart';

class MusicCategory {
  final String key;
  final String title;
  final String searchQuery;

  const MusicCategory({
    required this.key,
    required this.title,
    required this.searchQuery,
  });
}

/// Curated & searchable music catalog ported from Sine (https://github.com/taezeem14/Sine).
class CatalogService {
  static const List<MusicCategory> categories = [
    MusicCategory(
      key: 'for_you',
      title: 'For You',
      searchQuery: 'trending viral songs official audio 2026',
    ),
    MusicCategory(
      key: 'trending',
      title: 'Trending',
      searchQuery: 'billboard hot 100 global top 50 official audio',
    ),
    MusicCategory(
      key: 'pop',
      title: 'Pop',
      searchQuery: 'pop hits songs official audio',
    ),
    MusicCategory(
      key: 'hiphop',
      title: 'Hip-Hop',
      searchQuery: 'hip hop rap songs official audio',
    ),
    MusicCategory(
      key: 'bollywood',
      title: 'Bollywood',
      searchQuery: 'bollywood hindi hit song official audio',
    ),
    MusicCategory(
      key: 'pakistani',
      title: 'Pakistani',
      searchQuery: 'pakistani coke studio urdu hit song official audio',
    ),
    MusicCategory(
      key: 'lofi',
      title: 'Lo-Fi',
      searchQuery: 'chill lofi hip hop aesthetic beat',
    ),
    MusicCategory(
      key: 'rock',
      title: 'Rock',
      searchQuery: 'rock alternative anthems official audio',
    ),
    MusicCategory(
      key: 'electronic',
      title: 'Electronic',
      searchQuery: 'electronic synthwave edm song official audio',
    ),
  ];

  static final Map<String, List<Song>> _categoryCache = {};

  static bool _isValidMusicTrack(Song song) {
    final secs = song.duration.inSeconds;
    if (secs <= 0 || secs < 20 || secs > 600) return false;
    final lowerTitle = song.title.toLowerCase();
    const spamTerms = [
      '10 hour', '1 hour', '2 hour', 'full album', 'full playlist',
      'nonstop mix', 'breaking news', 'live news',
    ];
    return !spamTerms.any(lowerTitle.contains);
  }

  static Future<List<Song>> searchOnline(String query, {int limit = 25}) async {
    final cleanQ = query.trim();
    if (cleanQ.isEmpty) return [];

    try {
      final songs = await YouTubeMusicService.searchYouTube(cleanQ, limit: limit);
      final filtered = songs.where(_isValidMusicTrack).toList();
      if (filtered.isNotEmpty) return filtered.take(limit).toList();
      if (songs.isNotEmpty) return songs.take(limit).toList();
    } catch (e) {
      debugPrint('[CatalogService] YouTube search error: $e');
    }

    return _searchItunesFallback(cleanQ, limit: limit);
  }

  static Future<List<Song>> fetchCategory(String categoryKey, {bool forceRefresh = false}) async {
    if (!forceRefresh && _categoryCache.containsKey(categoryKey) && _categoryCache[categoryKey]!.isNotEmpty) {
      return _categoryCache[categoryKey]!;
    }

    final cat = categories.firstWhere(
      (c) => c.key == categoryKey,
      orElse: () => categories.first,
    );

    final songs = await searchOnline(cat.searchQuery, limit: 25);
    if (songs.isNotEmpty) {
      _categoryCache[categoryKey] = songs;
    }
    return songs;
  }

  static Future<List<Song>> _searchItunesFallback(String query, {int limit = 25}) async {
    try {
      final uri = Uri.parse(
        'https://itunes.apple.com/search?term=${Uri.encodeComponent(query)}&media=music&entity=song&limit=$limit',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final results = data['results'] as List? ?? [];
        final songs = <Song>[];
        for (final item in results) {
          final trackName = item['trackName'] as String?;
          final artistName = item['artistName'] as String?;
          final trackId = item['trackId'];
          if (trackName == null || trackName.isEmpty || artistName == null || artistName.isEmpty) {
            continue;
          }
          final rawArtwork = item['artworkUrl100'] as String? ?? '';
          final hdArtwork = rawArtwork.replaceAll('100x100bb', '600x600bb');
          final durationMs = (item['trackTimeMillis'] as num?)?.toInt() ?? 180000;
          songs.add(
            Song(
              id: 'itunes_${trackId ?? songs.length}',
              title: trackName,
              artist: artistName,
              duration: Duration(milliseconds: durationMs),
              artworkUrl: hdArtwork,
              // Leave streamUrl empty so StreamResolverService resolves full YouTube audio
              // matching the full song duration (instead of Apple's 30s preview).
              streamUrl: '',
              source: 'itunes',
            ),
          );
        }
        return songs;
      }
    } catch (e) {
      debugPrint('[CatalogService] iTunes fallback error: $e');
    }
    return [];
  }
}
