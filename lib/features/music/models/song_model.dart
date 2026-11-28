import 'package:flutter/foundation.dart';

/// Music track model ported from Sine (https://github.com/taezeem14/Sine)
@immutable
class Song {
  final String id;
  final String title;
  final String artist;
  final Duration duration;
  final String artworkUrl;
  final String streamUrl;
  final String? lyrics;
  final String source;

  const Song({
    required this.id,
    required this.title,
    required this.artist,
    required this.duration,
    required this.artworkUrl,
    required this.streamUrl,
    this.lyrics,
    this.source = 'youtube',
  });

  bool get isYouTube => source == 'youtube' || source.isEmpty;

  Song copyWith({
    String? id,
    String? title,
    String? artist,
    Duration? duration,
    String? artworkUrl,
    String? streamUrl,
    String? lyrics,
    String? source,
  }) {
    return Song(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      duration: duration ?? this.duration,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      streamUrl: streamUrl ?? this.streamUrl,
      lyrics: lyrics ?? this.lyrics,
      source: source ?? this.source,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'artist': artist,
      'duration_ms': duration.inMilliseconds,
      'artwork_url': artworkUrl,
      'stream_url': streamUrl,
      'lyrics': lyrics,
      'source': source,
    };
  }

  factory Song.fromMap(Map<String, dynamic> map) {
    final rawId = map['id']?.toString() ?? '';
    final rawStream = (map['stream_url'] ?? map['streamUrl'])?.toString() ?? '';
    final explicitSource = (map['source'] ?? map['sourceType'])?.toString();
    final inferredSource =
        (explicitSource != null && explicitSource.isNotEmpty) ? explicitSource : 'youtube';

    final durationVal = map['duration_ms'] ?? map['durationMs'];
    final int durationMs;
    if (durationVal is num) {
      durationMs = durationVal.toInt();
    } else if (durationVal != null) {
      durationMs = int.tryParse(durationVal.toString()) ?? 0;
    } else if (map['duration'] != null) {
      final rawDur = map['duration'] is num
          ? (map['duration'] as num).toInt()
          : (int.tryParse(map['duration'].toString()) ?? 0);
      durationMs = rawDur > 0 && rawDur < 10000 ? rawDur * 1000 : rawDur;
    } else {
      durationMs = 0;
    }

    final rawLyrics = map['lyrics']?.toString();
    return Song(
      id: rawId,
      title: map['title']?.toString() ?? 'Unknown Title',
      artist: map['artist']?.toString() ?? 'Unknown Artist',
      duration: Duration(milliseconds: durationMs.clamp(0, 86400000)),
      artworkUrl: (map['artwork_url'] ?? map['artworkUrl'])?.toString() ?? '',
      streamUrl: rawStream,
      lyrics: (rawLyrics != null && rawLyrics.trim().isNotEmpty && rawLyrics != 'null')
          ? rawLyrics.trim()
          : null,
      source: inferredSource,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Song && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Song(id: $id, title: $title, artist: $artist)';
}

/// Selected music clip metadata attached to Notes, Stories, Posts, Reels, Profile, or DMs
@immutable
class SelectedMusicClip {
  final Song song;
  final int clipStartMs;
  final int clipDurationMs;
  final String? lyricsSnippet;

  const SelectedMusicClip({
    required this.song,
    this.clipStartMs = 0,
    this.clipDurationMs = 30000,
    this.lyricsSnippet,
  });

  Map<String, dynamic> toMap() {
    return {
      'songId': song.id,
      'songTitle': song.title,
      'songArtist': song.artist,
      'songArtworkUrl': song.artworkUrl,
      'songStreamUrl': song.streamUrl,
      'songDurationMs': song.duration.inMilliseconds,
      'clipStartMs': clipStartMs,
      'clipDurationMs': clipDurationMs,
      'lyricsSnippet': lyricsSnippet,
    };
  }

  factory SelectedMusicClip.fromMap(Map<String, dynamic> map) {
    return SelectedMusicClip(
      song: Song(
        id: map['songId']?.toString() ?? '',
        title: map['songTitle']?.toString() ?? 'Original Audio',
        artist: map['songArtist']?.toString() ?? '',
        duration: Duration(milliseconds: (map['songDurationMs'] as num?)?.toInt() ?? 180000),
        artworkUrl: map['songArtworkUrl']?.toString() ?? '',
        streamUrl: map['songStreamUrl']?.toString() ?? '',
      ),
      clipStartMs: (map['clipStartMs'] as num?)?.toInt() ?? 0,
      clipDurationMs: (map['clipDurationMs'] as num?)?.toInt() ?? 30000,
      lyricsSnippet: map['lyricsSnippet']?.toString(),
    );
  }
}
