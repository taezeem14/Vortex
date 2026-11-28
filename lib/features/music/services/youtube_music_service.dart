import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../models/song_model.dart';
import 'music_log_service.dart';
import 'piped_service.dart';
import 'youtube_cipher_service.dart';

class YouTubePageResult {
  final List<Song> songs;
  final String? continuationToken;

  const YouTubePageResult({
    required this.songs,
    this.continuationToken,
  });
}

/// InnerTube + YoutubeExplode + Piped music search & audio stream engine ported from Sine.
class YouTubeMusicService {
  static final YoutubeExplode _yt = YoutubeExplode();
  static const int _maxCacheEntries = 100;
  static const Duration _streamCacheTtl = Duration(minutes: 30);
  static final Map<String, ({List<String> urls, DateTime cachedAt})> _streamCache = {};

  static const Map<String, dynamic> _webClientContext = {
    'client': {
      'clientName': 'WEB',
      'clientVersion': '2.20250312.01.00',
      'hl': 'en',
      'gl': 'US',
    }
  };

  static const Map<String, String> _innerTubeJsonHeaders = {
    'Content-Type': 'application/json',
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
  };

  static String? extractVideoId(String url) {
    try {
      return VideoId.parseVideoId(url.trim());
    } catch (_) {
      final regExp = RegExp(r'(?:v=|\/)([0-9A-Za-z_-]{11})');
      return regExp.firstMatch(url)?.group(1);
    }
  }

  static Duration parseDurationText(String? text) {
    if (text == null || text.trim().isEmpty) {
      return const Duration(minutes: 3, seconds: 30);
    }
    final parts = text.trim().split(':');
    try {
      if (parts.length == 3) {
        return Duration(
          hours: int.parse(parts[0]),
          minutes: int.parse(parts[1]),
          seconds: int.parse(parts[2]),
        );
      } else if (parts.length == 2) {
        return Duration(
          minutes: int.parse(parts[0]),
          seconds: int.parse(parts[1]),
        );
      }
    } catch (_) {}
    return const Duration(minutes: 3, seconds: 30);
  }

  static void invalidateCache(String videoId) {
    final cleanId = videoId.replaceFirst('yt_', '').trim();
    _streamCache.remove(cleanId);
    _streamCache.remove('${cleanId}_mp4');
  }

  static void _cacheStreams(String cleanId, List<String> urls) {
    if (_streamCache.length >= _maxCacheEntries) {
      _streamCache.remove(_streamCache.keys.first);
    }
    _streamCache[cleanId] = (urls: List.from(urls), cachedAt: DateTime.now());
  }

  static String? _extractText(dynamic obj) {
    if (obj is! Map) return null;
    final runs = obj['runs'];
    if (runs is List && runs.isNotEmpty && runs.first is Map) {
      return runs.first['text'] as String?;
    }
    return obj['simpleText'] as String?;
  }

  static String? _extractFullText(dynamic obj) {
    if (obj is! Map) return null;
    if (obj['simpleText'] is String) return obj['simpleText'] as String;
    final runs = obj['runs'];
    if (runs is List && runs.isNotEmpty) {
      final buf = StringBuffer();
      for (final r in runs) {
        if (r is Map && r['text'] != null) buf.write(r['text'].toString());
      }
      final res = buf.toString();
      return res.isNotEmpty ? res : null;
    }
    return null;
  }

  static ({String cleanTitle, String cleanArtist}) parseYouTubeMetadata(
    String rawTitle,
    String rawAuthor,
  ) {
    String cleanAuthor = rawAuthor
        .trim()
        .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s*\(Topic\)$', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+Topic$', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s*Official(\s+Channel)?$', caseSensitive: false), '')
        .trim();
    if (cleanAuthor.toLowerCase().endsWith('vevo') && cleanAuthor.length > 4) {
      cleanAuthor = cleanAuthor.substring(0, cleanAuthor.length - 4).trim();
    }

    final lowerAuthor = cleanAuthor.toLowerCase();
    final isPublisherOrCurator = lowerAuthor.contains('records') ||
        lowerAuthor.contains('series') ||
        lowerAuthor.contains('studio') ||
        lowerAuthor.contains('label') ||
        lowerAuthor.contains('nation') ||
        lowerAuthor.contains('lofi') ||
        lowerAuthor.contains('slowed') ||
        lowerAuthor.contains('vibes') ||
        lowerAuthor.contains('edits') ||
        cleanAuthor == 'YouTube' ||
        cleanAuthor == 'Unknown Artist';

    var t = rawTitle
        .replaceAll(
          RegExp(
            r'\((?:official\s*(?:music\s*)?video|official\s*audio|lyrics?|hd|4k|visualizer|remastered|prod\.|video|audio).*?\)',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(
          RegExp(
            r'\[(?:official\s*(?:music\s*)?video|official\s*audio|lyrics?|hd|4k|visualizer|remastered|prod\.|video|audio).*?\]',
            caseSensitive: false,
          ),
          '',
        )
        .trim();

    if (t.contains('|')) {
      t = t.split('|').first.trim();
    }

    String candidateArtist = '';
    String candidateTitle = t;

    final byMatch = RegExp(r'^(.*?)\s+by\s+(.*?)$', caseSensitive: false).firstMatch(t);
    final delimiterMatch = RegExp(r'\s+[-–—:]\s*|\s*[-–—:]\s+').firstMatch(t);
    if (byMatch != null) {
      candidateTitle = byMatch.group(1)?.trim() ?? t;
      candidateArtist = byMatch.group(2)?.trim() ?? '';
    } else if (delimiterMatch != null) {
      final partA = t.substring(0, delimiterMatch.start).trim();
      final partB = t.substring(delimiterMatch.end).trim();
      if (partA.isNotEmpty && partB.isNotEmpty) {
        final normAuthor = cleanAuthor.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
        final normA = partA.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
        final normB = partB.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
        final matchA = normAuthor.length >= 3 && (normA == normAuthor || normA.contains(normAuthor));
        final matchB = normAuthor.length >= 3 && (normB == normAuthor || normB.contains(normAuthor));

        if (matchB && !matchA) {
          candidateTitle = partA;
          candidateArtist = partB;
        } else if (matchA && !matchB) {
          candidateArtist = partA;
          candidateTitle = partB;
        } else if (isPublisherOrCurator) {
          candidateTitle = partA;
          candidateArtist = partB;
        } else {
          candidateArtist = partA;
          candidateTitle = partB;
        }
      }
    }

    String finalArtist = candidateArtist.replaceAll(RegExp(r'\(.*\)|\[.*\]'), '').trim();
    if (finalArtist.isEmpty && cleanAuthor.isNotEmpty && !isPublisherOrCurator) {
      finalArtist = cleanAuthor;
    }

    String finalTitle = candidateTitle
        .replaceAll(RegExp(r'^["“\x27]|["”\x27]$'), '')
        .replaceAll(RegExp(r'\(.*?\)|\[.*?\]'), '')
        .replaceAll(RegExp(r'\b(?:official|video|audio|lyrics|hd|4k|full song|lyric video)\b', caseSensitive: false), '')
        .trim();

    if (finalTitle.isEmpty) {
      finalTitle = t.isNotEmpty ? t : (rawTitle.trim().isNotEmpty ? rawTitle.trim() : 'Track');
    }

    return (
      cleanTitle: finalTitle,
      cleanArtist: finalArtist.isNotEmpty ? finalArtist : cleanAuthor,
    );
  }

  /// Multi-client InnerTube stream extractor with Piped proxy failover (from Sine).
  static Future<List<String>> getAudioStreamUrls(String videoId) async {
    final cleanId = videoId.replaceFirst('yt_', '').trim();
    if (cleanId.isEmpty) return [];

    final cached = _streamCache[cleanId];
    if (cached != null &&
        cached.urls.isNotEmpty &&
        DateTime.now().difference(cached.cachedAt) < _streamCacheTtl) {
      return List.from(cached.urls);
    }

    final clientProfiles = [
      [YoutubeApiClient.androidSdkless],
      [YoutubeApiClient.androidVr],
      [YoutubeApiClient.ios],
    ];

    for (final clients in clientProfiles) {
      try {
        final manifest = await _yt.videos.streamsClient
            .getManifest(
              cleanId,
              ytClients: clients,
              requireWatchPage: false,
            )
            .timeout(const Duration(seconds: 4));

        final candidates = <String>[];
        final mp4Audio = manifest.audioOnly.where((s) => s.container.name.toLowerCase() == 'mp4').toList();
        final webmAudio = manifest.audioOnly.where((s) => s.container.name.toLowerCase() == 'webm').toList();
        final muxedMp4 = manifest.muxed.where((s) => s.container.name.toLowerCase() == 'mp4').toList();

        // Prioritize lightweight pure audio streams before bulky muxed video.
        if (mp4Audio.isNotEmpty) {
          candidates.add(mp4Audio.withHighestBitrate().url.toString());
        }
        if (webmAudio.isNotEmpty) {
          candidates.add(webmAudio.withHighestBitrate().url.toString());
        }
        if (muxedMp4.isNotEmpty) {
          final itag18 = muxedMp4.firstWhere((s) => s.tag == 18, orElse: () => muxedMp4.first);
          candidates.add(itag18.url.toString());
        }

        if (candidates.isNotEmpty) {
          final unthrottled = await Future.wait(
            candidates.map((c) => YouTubeCipherService.unthrottleUrl(c)),
          );
          _cacheStreams(cleanId, unthrottled);
          return unthrottled;
        }
      } catch (e) {
        MusicLogService.w('YouTubeEngine', 'InnerTube attempt failed for $cleanId: $e');
        continue;
      }
    }

    try {
      final pipedUrl = await PipedService.getAudioStream(cleanId);
      if (pipedUrl != null && pipedUrl.isNotEmpty) {
        _cacheStreams(cleanId, [pipedUrl]);
        return [pipedUrl];
      }
    } catch (_) {}

    return [];
  }

  static bool _isLiveRenderer(Map v) {
    final badges = v['badges'];
    if (badges is List) {
      for (final b in badges) {
        if (b is Map && (b['metadataBadgeRenderer']?['style']?.toString() ?? '').contains('LIVE')) {
          return true;
        }
      }
    }
    return false;
  }

  static Song? _songFromInnerTubeVideoMap(Map v) {
    final vId = v['videoId']?.toString().trim();
    if (vId == null || vId.isEmpty || _isLiveRenderer(v) || v['isPlayable'] == false) return null;

    final rawTitle = _extractFullText(v['title']) ?? _extractText(v['title']) ?? '';
    if (rawTitle.isEmpty || rawTitle == '[Deleted video]' || rawTitle == '[Private video]') return null;

    final rawAuthor = _extractText(v['ownerText']) ??
        _extractText(v['shortBylineText']) ??
        _extractText(v['longBylineText']) ??
        'YouTube';

    final durText = _extractText(v['lengthText']);
    final parsedDur = parseDurationText(durText);
    final meta = parseYouTubeMetadata(rawTitle, rawAuthor);
    final thumbs = v['thumbnail']?['thumbnails'] as List?;
    var art = (thumbs != null && thumbs.isNotEmpty && thumbs.last is Map)
        ? (thumbs.last['url']?.toString() ?? 'https://i.ytimg.com/vi/$vId/hqdefault.jpg')
        : 'https://i.ytimg.com/vi/$vId/hqdefault.jpg';
    if (art.startsWith('//')) art = 'https:$art';

    return Song(
      id: 'yt_$vId',
      title: meta.cleanTitle,
      artist: meta.cleanArtist.isNotEmpty ? meta.cleanArtist : rawAuthor,
      duration: parsedDur,
      artworkUrl: art,
      streamUrl: 'https://www.youtube.com/watch?v=$vId',
      source: 'youtube',
    );
  }

  static String? _walkInnerTubeItems(
    dynamic node,
    List<Song> outSongs,
    Set<String> seenIds, {
    int? maxItems,
  }) {
    String? foundToken;
    if (node is List) {
      for (final element in node) {
        final t = _walkInnerTubeItems(element, outSongs, seenIds, maxItems: maxItems);
        if (t != null && t.isNotEmpty) foundToken = t;
      }
      return foundToken;
    }
    if (node is! Map) return null;

    if (node.containsKey('continuationItemRenderer')) {
      final cir = node['continuationItemRenderer'];
      if (cir is Map) {
        final direct = cir['continuationEndpoint']?['continuationCommand']?['token']?.toString();
        if (direct != null && direct.isNotEmpty) return direct;
      }
    }

    final renderer = node['videoRenderer'] ?? node['compactVideoRenderer'];
    if (renderer is Map) {
      if (maxItems == null || outSongs.length < maxItems) {
        final vId = renderer['videoId']?.toString().trim();
        if (vId != null && vId.isNotEmpty && seenIds.add(vId)) {
          final song = _songFromInnerTubeVideoMap(renderer);
          if (song != null) outSongs.add(song);
        }
      }
      return foundToken;
    }

    for (final entry in node.entries) {
      final key = entry.key.toString();
      if (key == 'secondaryResults' || key == 'responseContext' || key == 'topbar') continue;
      final t = _walkInnerTubeItems(entry.value, outSongs, seenIds, maxItems: maxItems);
      if (t != null && t.isNotEmpty) foundToken = t;
    }
    return foundToken;
  }

  static Future<YouTubePageResult> searchYouTubePaged(
    String query, {
    String? continuationToken,
    Set<String>? seenIds,
    int? maxItems,
  }) async {
    final seen = seenIds ?? <String>{};
    try {
      final Map<String, dynamic> reqMap = {'context': _webClientContext};
      if (continuationToken != null && continuationToken.isNotEmpty) {
        reqMap['continuation'] = continuationToken;
      } else {
        reqMap['query'] = query;
        reqMap['params'] = 'EgIQAQ==';
      }

      final resp = await http
          .post(
            Uri.parse('https://www.youtube.com/youtubei/v1/search?prettyPrint=false'),
            headers: _innerTubeJsonHeaders,
            body: jsonEncode(reqMap),
          )
          .timeout(const Duration(seconds: 8));

      if (resp.statusCode == 200) {
        final json = jsonDecode(resp.body) as Map<String, dynamic>;
        final songs = <Song>[];
        final nextToken = _walkInnerTubeItems(json, songs, seen, maxItems: maxItems);
        if (songs.isNotEmpty) {
          return YouTubePageResult(songs: songs, continuationToken: nextToken);
        }
      }
    } catch (e) {
      debugPrint('InnerTube search error: $e');
    }

    final effectiveLimit = maxItems ?? 25;

    try {
      final searchList = await _yt.search.search(query).timeout(const Duration(seconds: 5));
      final fallbackSongs = <Song>[];
      for (final video in searchList.take(effectiveLimit)) {
        if (video.isLive) continue;
        if (!seen.add(video.id.value)) continue;
        final meta = parseYouTubeMetadata(video.title, video.author);
        fallbackSongs.add(
          Song(
            id: 'yt_${video.id.value}',
            title: meta.cleanTitle,
            artist: meta.cleanArtist.isNotEmpty ? meta.cleanArtist : video.author,
            duration: video.duration ?? const Duration(minutes: 3, seconds: 30),
            artworkUrl: video.thumbnails.highResUrl.isNotEmpty
                ? video.thumbnails.highResUrl
                : 'https://i.ytimg.com/vi/${video.id.value}/hqdefault.jpg',
            streamUrl: 'https://www.youtube.com/watch?v=${video.id.value}',
            source: 'youtube',
          ),
        );
      }
      if (fallbackSongs.isNotEmpty) return YouTubePageResult(songs: fallbackSongs);
    } catch (_) {}

    try {
      final pipedItems = await PipedService.search(query);
      final pipedSongs = <Song>[];
      for (final item in pipedItems.take(effectiveLimit)) {
        final rawUrl = item['url'] as String? ?? '';
        final vid = extractVideoId(rawUrl) ?? rawUrl.replaceFirst('/watch?v=', '').split('&').first.trim();
        if (vid.isEmpty || !seen.add(vid)) continue;
        final durSecs = (item['duration'] as num?)?.toInt() ?? 210;
        if (durSecs <= 0) continue;
        final rawTitle = item['title'] as String? ?? 'Track';
        final rawAuthor = item['uploaderName'] as String? ?? 'Artist';
        final meta = parseYouTubeMetadata(rawTitle, rawAuthor);
        pipedSongs.add(
          Song(
            id: 'yt_$vid',
            title: meta.cleanTitle,
            artist: meta.cleanArtist.isNotEmpty ? meta.cleanArtist : rawAuthor,
            duration: Duration(seconds: durSecs),
            artworkUrl: item['thumbnail'] as String? ?? 'https://i.ytimg.com/vi/$vid/hqdefault.jpg',
            streamUrl: 'https://www.youtube.com/watch?v=$vid',
            source: 'youtube',
          ),
        );
      }
      if (pipedSongs.isNotEmpty) return YouTubePageResult(songs: pipedSongs);
    } catch (_) {}

    return const YouTubePageResult(songs: []);
  }

  static Future<List<Song>> searchYouTube(String query, {int limit = 25}) async {
    final page = await searchYouTubePaged(query, maxItems: limit);
    return page.songs;
  }
}
