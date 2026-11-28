import 'package:cloud_firestore/cloud_firestore.dart';
import '../../music/models/song_model.dart';

class PostModel {
  final String postId;
  final String authorId;
  final String caption;
  final List<String> mediaURLs;
  final String mediaType;
  final List<String> likes;
  final int likesCount;
  final int commentsCount;
  final List<String> tags;
  final String? location;
  final DateTime createdAt;
  final bool isArchived;
  final String? songId;
  final String? audioTrack;
  final String? audioArtist;
  final String? audioArtworkUrl;
  final int clipStartMs;
  final bool isTrendingAudio;
  final bool hideLikeCount;
  final bool commentsDisabled;

  PostModel({
    required this.postId,
    required this.authorId,
    required this.caption,
    required this.mediaURLs,
    required this.mediaType,
    this.likes = const [],
    this.likesCount = 0,
    this.commentsCount = 0,
    this.tags = const [],
    this.location,
    required this.createdAt,
    this.isArchived = false,
    this.songId,
    this.audioTrack,
    this.audioArtist,
    this.audioArtworkUrl,
    this.clipStartMs = 0,
    this.isTrendingAudio = false,
    this.hideLikeCount = false,
    this.commentsDisabled = false,
  });

  bool get hasMusic => audioTrack != null && audioTrack!.trim().isNotEmpty;

  Song? toSong() {
    if (!hasMusic) return null;
    return Song(
      id: songId ?? 'post_$postId',
      title: audioTrack!,
      artist: audioArtist ?? '',
      duration: const Duration(minutes: 3, seconds: 30),
      artworkUrl: audioArtworkUrl ?? '',
      streamUrl: '',
    );
  }

  PostModel copyWith({
    String? postId,
    String? authorId,
    String? caption,
    List<String>? mediaURLs,
    String? mediaType,
    List<String>? likes,
    int? likesCount,
    int? commentsCount,
    List<String>? tags,
    String? location,
    DateTime? createdAt,
    bool? isArchived,
    String? songId,
    String? audioTrack,
    String? audioArtist,
    String? audioArtworkUrl,
    int? clipStartMs,
    bool? isTrendingAudio,
    bool? hideLikeCount,
    bool? commentsDisabled,
  }) {
    return PostModel(
      postId: postId ?? this.postId,
      authorId: authorId ?? this.authorId,
      caption: caption ?? this.caption,
      mediaURLs: mediaURLs ?? this.mediaURLs,
      mediaType: mediaType ?? this.mediaType,
      likes: likes ?? this.likes,
      likesCount: likesCount ?? this.likesCount,
      commentsCount: commentsCount ?? this.commentsCount,
      tags: tags ?? this.tags,
      location: location ?? this.location,
      createdAt: createdAt ?? this.createdAt,
      isArchived: isArchived ?? this.isArchived,
      songId: songId ?? this.songId,
      audioTrack: audioTrack ?? this.audioTrack,
      audioArtist: audioArtist ?? this.audioArtist,
      audioArtworkUrl: audioArtworkUrl ?? this.audioArtworkUrl,
      clipStartMs: clipStartMs ?? this.clipStartMs,
      isTrendingAudio: isTrendingAudio ?? this.isTrendingAudio,
      hideLikeCount: hideLikeCount ?? this.hideLikeCount,
      commentsDisabled: commentsDisabled ?? this.commentsDisabled,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'postId': postId,
      'authorId': authorId,
      'caption': caption,
      'mediaURLs': mediaURLs,
      'mediaType': mediaType,
      'likes': likes,
      'likesCount': likesCount,
      'commentsCount': commentsCount,
      'tags': tags,
      'location': location,
      'createdAt': Timestamp.fromDate(createdAt),
      'isArchived': isArchived,
      'songId': songId,
      'audioTrack': audioTrack,
      'audioArtist': audioArtist,
      'audioArtworkUrl': audioArtworkUrl,
      'clipStartMs': clipStartMs,
      'isTrendingAudio': isTrendingAudio,
      'hideLikeCount': hideLikeCount,
      'commentsDisabled': commentsDisabled,
    };
  }

  factory PostModel.fromJson(Map<String, dynamic> json) {
    DateTime parseDateTime(dynamic value) {
      if (value is Timestamp) return value.toDate();
      if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
      return DateTime.now();
    }

    return PostModel(
      postId: json['postId'] ?? '',
      authorId: json['authorId'] ?? '',
      caption: json['caption'] ?? '',
      mediaURLs: List<String>.from(json['mediaURLs'] ?? []),
      mediaType: json['mediaType'] ?? 'image',
      likes: List<String>.from(json['likes'] ?? []),
      likesCount: json['likesCount'] ?? 0,
      commentsCount: json['commentsCount'] ?? 0,
      tags: List<String>.from(json['tags'] ?? []),
      location: json['location'],
      createdAt: parseDateTime(json['createdAt']),
      isArchived: json['isArchived'] ?? false,
      songId: json['songId'],
      audioTrack: json['audioTrack'],
      audioArtist: json['audioArtist'],
      audioArtworkUrl: json['audioArtworkUrl'],
      clipStartMs: (json['clipStartMs'] as num?)?.toInt() ?? 0,
      isTrendingAudio: json['isTrendingAudio'] ?? false,
      hideLikeCount: json['hideLikeCount'] ?? false,
      commentsDisabled: json['commentsDisabled'] ?? false,
    );
  }
}
