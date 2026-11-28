import 'package:cloud_firestore/cloud_firestore.dart';
import '../../music/models/song_model.dart';

class StatusModel {
  final String statusId;
  final String authorId;
  final String mediaURL;
  final String mediaType;
  final String? caption;
  final String? backgroundColor;
  final List<String> viewers;
  final int viewsCount;
  final Map<String, dynamic> viewerTimestamps;
  final List<String> likes;
  final bool isCloseFriends;
  final String? songId;
  final String? audioTrack;
  final String? audioArtist;
  final String? audioArtworkUrl;
  final int clipStartMs;
  final DateTime expiresAt;
  final DateTime createdAt;

  StatusModel({
    required this.statusId,
    required this.authorId,
    required this.mediaURL,
    required this.mediaType,
    this.caption,
    this.backgroundColor,
    this.viewers = const [],
    this.viewsCount = 0,
    this.viewerTimestamps = const {},
    this.likes = const [],
    this.isCloseFriends = false,
    this.songId,
    this.audioTrack,
    this.audioArtist,
    this.audioArtworkUrl,
    this.clipStartMs = 0,
    required this.expiresAt,
    required this.createdAt,
  });

  bool get hasMusic => audioTrack != null && audioTrack!.trim().isNotEmpty;

  Song? toSong() {
    if (!hasMusic) return null;
    return Song(
      id: songId ?? 'story_$statusId',
      title: audioTrack!,
      artist: audioArtist ?? '',
      duration: const Duration(minutes: 3, seconds: 30),
      artworkUrl: audioArtworkUrl ?? '',
      streamUrl: '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'statusId': statusId,
      'authorId': authorId,
      'mediaURL': mediaURL,
      'mediaType': mediaType,
      'caption': caption,
      'backgroundColor': backgroundColor,
      'viewers': viewers,
      'viewsCount': viewsCount,
      'viewerTimestamps': viewerTimestamps,
      'likes': likes,
      'isCloseFriends': isCloseFriends,
      'songId': songId,
      'audioTrack': audioTrack,
      'audioArtist': audioArtist,
      'audioArtworkUrl': audioArtworkUrl,
      'clipStartMs': clipStartMs,
      'expiresAt': Timestamp.fromDate(expiresAt),
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory StatusModel.fromJson(Map<String, dynamic> json) {
    DateTime parseDateTime(dynamic value) {
      if (value is Timestamp) return value.toDate();
      if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
      return DateTime.now();
    }

    return StatusModel(
      statusId: json['statusId'] ?? '',
      authorId: json['authorId'] ?? '',
      mediaURL: json['mediaURL'] ?? '',
      mediaType: json['mediaType'] ?? 'image',
      caption: json['caption'],
      backgroundColor: json['backgroundColor'],
      viewers: List<String>.from(json['viewers'] ?? []),
      viewsCount: json['viewsCount'] ?? 0,
      viewerTimestamps: Map<String, dynamic>.from(json['viewerTimestamps'] ?? {}),
      likes: List<String>.from(json['likes'] ?? []),
      isCloseFriends: json['isCloseFriends'] ?? false,
      songId: json['songId'],
      audioTrack: json['audioTrack'],
      audioArtist: json['audioArtist'],
      audioArtworkUrl: json['audioArtworkUrl'],
      clipStartMs: (json['clipStartMs'] as num?)?.toInt() ?? 0,
      expiresAt: parseDateTime(json['expiresAt']),
      createdAt: parseDateTime(json['createdAt']),
    );
  }
}
