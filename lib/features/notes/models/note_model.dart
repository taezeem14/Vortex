import 'package:cloud_firestore/cloud_firestore.dart';
import '../../music/models/song_model.dart';

class NoteModel {
  final String noteId;
  final String authorId;
  final String text;
  final String? songId;
  final String? songTitle;
  final String? songArtist;
  final String? songArtworkUrl;
  final String? songStreamUrl;
  final int songDurationMs;
  final int clipStartMs;
  final int clipDurationMs;
  final String? lyricsSnippet;
  final String audience; // 'followers' or 'close_friends'
  final List<String> likes;
  final DateTime createdAt;
  final DateTime expiresAt;

  const NoteModel({
    required this.noteId,
    required this.authorId,
    required this.text,
    this.songId,
    this.songTitle,
    this.songArtist,
    this.songArtworkUrl,
    this.songStreamUrl,
    this.songDurationMs = 180000,
    this.clipStartMs = 0,
    this.clipDurationMs = 30000,
    this.lyricsSnippet,
    this.audience = 'followers',
    this.likes = const [],
    required this.createdAt,
    required this.expiresAt,
  });

  bool get hasMusic => songTitle != null && songTitle!.trim().isNotEmpty;
  bool get isExpired => DateTime.now().isAfter(expiresAt);
  bool get isCloseFriends => audience == 'close_friends';

  Song? toSong() {
    if (!hasMusic) return null;
    return Song(
      id: songId ?? 'note_$noteId',
      title: songTitle!,
      artist: songArtist ?? '',
      duration: Duration(milliseconds: songDurationMs > 0 ? songDurationMs : 180000),
      artworkUrl: songArtworkUrl ?? '',
      streamUrl: songStreamUrl ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'noteId': noteId,
      'authorId': authorId,
      'text': text,
      'songId': songId,
      'songTitle': songTitle,
      'songArtist': songArtist,
      'songArtworkUrl': songArtworkUrl,
      'songStreamUrl': songStreamUrl,
      'songDurationMs': songDurationMs,
      'clipStartMs': clipStartMs,
      'clipDurationMs': clipDurationMs,
      'lyricsSnippet': lyricsSnippet,
      'audience': audience,
      'likes': likes,
      'createdAt': Timestamp.fromDate(createdAt),
      'expiresAt': Timestamp.fromDate(expiresAt),
    };
  }

  factory NoteModel.fromJson(Map<String, dynamic> json, {String? docId}) {
    DateTime parseDate(dynamic val, {DateTime? fallback}) {
      if (val is Timestamp) return val.toDate();
      if (val is int) return DateTime.fromMillisecondsSinceEpoch(val);
      if (val is String) return DateTime.tryParse(val) ?? fallback ?? DateTime.now();
      return fallback ?? DateTime.now();
    }

    final rawLikes = json['likes'];
    final safeLikes = rawLikes is Iterable
        ? rawLikes.whereType<String>().toList()
        : const <String>[];

    final created = parseDate(json['createdAt']);
    final expires = parseDate(
      json['expiresAt'],
      fallback: created.add(const Duration(hours: 24)),
    );

    return NoteModel(
      noteId: json['noteId']?.toString() ?? docId ?? '',
      authorId: json['authorId']?.toString() ?? docId ?? '',
      text: json['text']?.toString() ?? '',
      songId: json['songId']?.toString(),
      songTitle: json['songTitle']?.toString(),
      songArtist: json['songArtist']?.toString(),
      songArtworkUrl: json['songArtworkUrl']?.toString(),
      songStreamUrl: json['songStreamUrl']?.toString(),
      songDurationMs: (json['songDurationMs'] as num?)?.toInt() ?? 180000,
      clipStartMs: (json['clipStartMs'] as num?)?.toInt() ?? 0,
      clipDurationMs: (json['clipDurationMs'] as num?)?.toInt() ?? 30000,
      lyricsSnippet: json['lyricsSnippet']?.toString(),
      audience: json['audience']?.toString() ?? 'followers',
      likes: safeLikes,
      createdAt: created,
      expiresAt: expires,
    );
  }
}
