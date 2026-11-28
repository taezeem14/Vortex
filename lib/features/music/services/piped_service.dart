import 'dart:convert';
import 'package:http/http.dart' as http;
import 'music_log_service.dart';

/// Piped API service ported from Sine — YouTube audio proxy with multi-instance failover.
class PipedService {
  PipedService._();

  static const _instances = [
    'https://api.piped.projectsegfau.lt',
    'https://pipedapi.in.projectsegfau.lt',
    'https://pipedapi.kavin.rocks',
    'https://pipedapi.adminforge.de',
    'https://piped-api.lunar.icu',
  ];

  static final Map<String, DateTime> _cooldowns = {};
  static const Duration _failureCooldown = Duration(minutes: 5);

  static List<String> get _healthyInstances {
    final now = DateTime.now();
    final healthy = _instances.where((inst) {
      final cd = _cooldowns[inst];
      return cd == null || now.difference(cd) >= _failureCooldown;
    }).toList();
    return healthy.isNotEmpty ? healthy : List<String>.from(_instances);
  }

  static void _markInstanceFailure(String instance) {
    _cooldowns[instance] = DateTime.now();
  }

  static final Map<String, _CachedStream> _cache = {};
  static const _cacheTtl = Duration(minutes: 45);

  static Future<String?> getAudioStream(String videoId) async {
    final cached = _cache[videoId];
    if (cached != null && DateTime.now().difference(cached.timestamp) < _cacheTtl) {
      return cached.url;
    }

    for (final instance in _healthyInstances) {
      try {
        final url = Uri.parse('$instance/streams/$videoId');
        final resp = await http.get(url, headers: {
          'Accept': 'application/json',
          'User-Agent': 'Vortex-Sine/1.0 (Android ExoPlayer)',
        }).timeout(const Duration(milliseconds: 2500));

        if (resp.statusCode != 200) {
          _markInstanceFailure(instance);
          continue;
        }

        final decoded = jsonDecode(resp.body);
        if (decoded is! Map) {
          _markInstanceFailure(instance);
          continue;
        }
        final data = Map<String, dynamic>.from(decoded);
        final audioStreams = data['audioStreams'] as List? ?? [];
        final proxyUrl = data['proxyUrl'] as String?;

        if (audioStreams.isEmpty) {
          _markInstanceFailure(instance);
          continue;
        }

        final sorted = audioStreams
            .whereType<Map>()
            .map((s) => Map<String, dynamic>.from(s))
            .toList();
        if (sorted.isEmpty) {
          _markInstanceFailure(instance);
          continue;
        }

        sorted.sort((a, b) {
          final bitrateA = (a['bitrate'] as num?) ?? 0;
          final bitrateB = (b['bitrate'] as num?) ?? 0;
          final formatA = (a['format'] as String? ?? '').toUpperCase();
          final formatB = (b['format'] as String? ?? '').toUpperCase();
          final isM4aA = formatA.contains('M4A') || formatA.contains('MP4') ? 1 : 0;
          final isM4aB = formatB.contains('M4A') || formatB.contains('MP4') ? 1 : 0;
          if (isM4aA != isM4aB) return isM4aB - isM4aA;
          return bitrateB.compareTo(bitrateA);
        });

        final best = sorted.first;
        String streamUrl = best['url'] as String? ?? '';
        if (streamUrl.isEmpty) continue;

        if (streamUrl.contains('googlevideo.com') && proxyUrl != null && proxyUrl.isNotEmpty) {
          final parsed = Uri.parse(streamUrl);
          final proxyBase = Uri.parse(proxyUrl);
          final basePath = proxyBase.path.endsWith('/')
              ? proxyBase.path.substring(0, proxyBase.path.length - 1)
              : proxyBase.path;

          final mergedParams = Map<String, String>.from(parsed.queryParameters);
          mergedParams['host'] = parsed.host;

          streamUrl = Uri(
            scheme: proxyBase.scheme,
            host: proxyBase.host,
            port: proxyBase.hasPort ? proxyBase.port : null,
            path: '$basePath${parsed.path}',
            queryParameters: mergedParams,
          ).toString();
        }

        if (_cache.length >= 60) {
          cleanCache();
          if (_cache.length >= 60) {
            _cache.remove(_cache.keys.first);
          }
        }
        _cache[videoId] = _CachedStream(url: streamUrl, timestamp: DateTime.now());
        MusicLogService.stream('PipedService', 'Resolved proxy audio for "$videoId" via $instance');
        return streamUrl;
      } catch (e) {
        _markInstanceFailure(instance);
        continue;
      }
    }

    final invidiousHosts = [
      'https://invidious.projectsegfau.lt',
      'https://invidious.perennialte.ch',
    ];

    for (final host in invidiousHosts) {
      try {
        final streamUrl = '$host/latest_version?id=$videoId&itag=140&local=true';
        final check = await http.head(Uri.parse(streamUrl), headers: {
          'User-Agent': 'Vortex-Sine/1.0 (Android ExoPlayer)',
        }).timeout(const Duration(seconds: 4));
        if (check.statusCode == 200 || check.statusCode == 302) {
          return streamUrl;
        }
      } catch (_) {}
    }

    return null;
  }

  static Future<List<Map<String, dynamic>>> search(String query) async {
    for (final instance in _healthyInstances) {
      try {
        final url = Uri.parse('$instance/search?q=${Uri.encodeComponent(query)}&filter=music_songs');
        final resp = await http.get(url, headers: {
          'Accept': 'application/json',
        }).timeout(const Duration(seconds: 6));

        if (resp.statusCode != 200) {
          _markInstanceFailure(instance);
          continue;
        }

        final decoded = jsonDecode(resp.body);
        if (decoded is! Map) {
          _markInstanceFailure(instance);
          continue;
        }
        final data = Map<String, dynamic>.from(decoded);
        final items = data['items'] as List? ?? [];
        return items
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .where((item) => (item['type'] as String? ?? '') == 'stream')
            .take(15)
            .toList();
      } catch (_) {
        _markInstanceFailure(instance);
        continue;
      }
    }
    return [];
  }

  static void cleanCache() {
    final now = DateTime.now();
    _cache.removeWhere((_, v) => now.difference(v.timestamp) >= _cacheTtl);
  }
}

class _CachedStream {
  final String url;
  final DateTime timestamp;
  const _CachedStream({required this.url, required this.timestamp});
}
