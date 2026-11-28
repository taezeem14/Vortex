import 'package:cloud_firestore/cloud_firestore.dart';
import '../../music/models/song_model.dart';

class ReelModel {
  final String reelId;
  final String authorId;
  final String videoURL;
  final String caption;
  final List<String> likes;
  final int commentsCount;
  final String? songId;
  final String? audioTrack;
  final String? audioArtist;
  final String? audioArtworkUrl;
  final int clipStartMs;
  final DateTime createdAt;

  ReelModel({
    required this.reelId,
    required this.authorId,
    required this.videoURL,
    required this.caption,
    required this.likes,
    this.commentsCount = 0,
    this.songId,
    this.audioTrack,
    this.audioArtist,
    this.audioArtworkUrl,
    this.clipStartMs = 0,
    required this.createdAt,
  });

  bool get hasMusic => audioTrack != null && audioTrack!.trim().isNotEmpty;

  Song? toSong() {
    if (!hasMusic) return null;
    return Song(
      id: songId ?? 'reel_$reelId',
      title: audioTrack!,
      artist: audioArtist ?? '',
      duration: const Duration(minutes: 3, seconds: 30),
      artworkUrl: audioArtworkUrl ?? '',
      streamUrl: '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'reelId': reelId,
      'authorId': authorId,
      'videoURL': videoURL,
      'caption': caption,
      'likes': likes,
      'commentsCount': commentsCount,
      'songId': songId,
      'audioTrack': audioTrack,
      'audioArtist': audioArtist,
      'audioArtworkUrl': audioArtworkUrl,
      'clipStartMs': clipStartMs,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory ReelModel.fromJson(Map<String, dynamic> json) {
    DateTime parseDateTime(dynamic value) {
      if (value is Timestamp) return value.toDate();
      if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
      return DateTime.now();
    }

    return ReelModel(
      reelId: json['reelId'] ?? '',
      authorId: json['authorId'] ?? '',
      videoURL: json['videoURL'] ?? '',
      caption: json['caption'] ?? '',
      likes: List<String>.from(json['likes'] ?? []),
      commentsCount: json['commentsCount'] ?? 0,
      songId: json['songId'],
      audioTrack: json['audioTrack'],
      audioArtist: json['audioArtist'],
      audioArtworkUrl: json['audioArtworkUrl'],
      clipStartMs: (json['clipStartMs'] as num?)?.toInt() ?? 0,
      createdAt: parseDateTime(json['createdAt']),
    );
  }
}
