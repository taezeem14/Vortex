import 'package:cloud_firestore/cloud_firestore.dart';
import '../../music/models/song_model.dart';

class UserModel {
  final String uid;
  final String displayName;
  final String email;
  final String photoURL;
  final String? coverURL;
  final String username;
  final String bio;
  final String? pronouns;
  final String? website;
  final bool _isOnline;
  final DateTime? lastSeen;
  final DateTime? createdAt;
  final List<String> followers;
  final List<String> following;
  final int postsCount;
  final String? fcmToken;
  final bool hasSetupUsername;
  final bool isVerified;
  final bool isBanned;
  final bool isAdmin;
  final String? customBadgeText;
  final String? customBadgeColor;
  final String? customBadgeIcon;

  // Instagram Profile Music (Sine-powered)
  final String? profileSongId;
  final String? profileSongTitle;
  final String? profileSongArtist;
  final String? profileSongArtworkUrl;
  final int profileSongClipStartMs;

  UserModel({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.photoURL,
    this.coverURL,
    required this.username,
    this.bio = '',
    this.pronouns,
    this.website,
    bool isOnline = false,
    this.lastSeen,
    this.createdAt,
    this.followers = const [],
    this.following = const [],
    this.postsCount = 0,
    this.fcmToken,
    this.hasSetupUsername = false,
    this.isVerified = false,
    this.isBanned = false,
    this.isAdmin = false,
    this.customBadgeText,
    this.customBadgeColor,
    this.customBadgeIcon,
    this.profileSongId,
    this.profileSongTitle,
    this.profileSongArtist,
    this.profileSongArtworkUrl,
    this.profileSongClipStartMs = 0,
  }) : _isOnline = isOnline;

  bool get isOnline {
    if (!_isOnline) return false;
    if (lastSeen == null) return false;
    return DateTime.now().difference(lastSeen!).inMinutes < 3;
  }

  bool get hasProfileSong => profileSongTitle != null && profileSongTitle!.trim().isNotEmpty;

  Song? toProfileSong() {
    if (!hasProfileSong) return null;
    return Song(
      id: profileSongId ?? 'profile_$uid',
      title: profileSongTitle!,
      artist: profileSongArtist ?? '',
      duration: const Duration(minutes: 3, seconds: 30),
      artworkUrl: profileSongArtworkUrl ?? '',
      streamUrl: '',
    );
  }

  UserModel copyWith({
    String? uid,
    String? displayName,
    String? email,
    String? photoURL,
    String? coverURL,
    String? username,
    String? bio,
    String? pronouns,
    String? website,
    bool? isOnline,
    DateTime? lastSeen,
    DateTime? createdAt,
    List<String>? followers,
    List<String>? following,
    int? postsCount,
    String? fcmToken,
    bool? hasSetupUsername,
    bool? isVerified,
    bool? isBanned,
    bool? isAdmin,
    String? customBadgeText,
    String? customBadgeColor,
    String? customBadgeIcon,
    String? profileSongId,
    String? profileSongTitle,
    String? profileSongArtist,
    String? profileSongArtworkUrl,
    int? profileSongClipStartMs,
    bool clearProfileSong = false,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      photoURL: photoURL ?? this.photoURL,
      coverURL: coverURL ?? this.coverURL,
      username: username ?? this.username,
      bio: bio ?? this.bio,
      pronouns: pronouns ?? this.pronouns,
      website: website ?? this.website,
      isOnline: isOnline ?? _isOnline,
      lastSeen: lastSeen ?? this.lastSeen,
      createdAt: createdAt ?? this.createdAt,
      followers: followers ?? this.followers,
      following: following ?? this.following,
      postsCount: postsCount ?? this.postsCount,
      fcmToken: fcmToken ?? this.fcmToken,
      hasSetupUsername: hasSetupUsername ?? this.hasSetupUsername,
      isVerified: isVerified ?? this.isVerified,
      isBanned: isBanned ?? this.isBanned,
      isAdmin: isAdmin ?? this.isAdmin,
      customBadgeText: customBadgeText ?? this.customBadgeText,
      customBadgeColor: customBadgeColor ?? this.customBadgeColor,
      customBadgeIcon: customBadgeIcon ?? this.customBadgeIcon,
      profileSongId: clearProfileSong ? null : (profileSongId ?? this.profileSongId),
      profileSongTitle: clearProfileSong ? null : (profileSongTitle ?? this.profileSongTitle),
      profileSongArtist: clearProfileSong ? null : (profileSongArtist ?? this.profileSongArtist),
      profileSongArtworkUrl: clearProfileSong ? null : (profileSongArtworkUrl ?? this.profileSongArtworkUrl),
      profileSongClipStartMs: clearProfileSong ? 0 : (profileSongClipStartMs ?? this.profileSongClipStartMs),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'displayName': displayName,
      'email': email,
      'photoURL': photoURL,
      'coverURL': coverURL,
      'username': username,
      'bio': bio,
      'pronouns': pronouns,
      'website': website,
      'isOnline': _isOnline,
      'lastSeen': lastSeen != null ? Timestamp.fromDate(lastSeen!) : null,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : null,
      'followers': followers,
      'following': following,
      'postsCount': postsCount,
      'fcmToken': fcmToken,
      'hasSetupUsername': hasSetupUsername,
      'isVerified': isVerified,
      'isBanned': isBanned,
      'isAdmin': isAdmin,
      'customBadgeText': customBadgeText,
      'customBadgeColor': customBadgeColor,
      'customBadgeIcon': customBadgeIcon,
      'profileSongId': profileSongId,
      'profileSongTitle': profileSongTitle,
      'profileSongArtist': profileSongArtist,
      'profileSongArtworkUrl': profileSongArtworkUrl,
      'profileSongClipStartMs': profileSongClipStartMs,
    };
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    DateTime? parseDateTime(dynamic value) {
      if (value is Timestamp) return value.toDate();
      if (value is String) return DateTime.tryParse(value);
      return null;
    }

    final rawUsername = (json['username'] ?? '').toString().trim();
    final bool resolvedHasSetupUsername;
    if (json['hasSetupUsername'] == true) {
      resolvedHasSetupUsername = true;
    } else if (json['needsUsernameSetup'] == true) {
      resolvedHasSetupUsername = false;
    } else {
      // Existing / legacy accounts that already have a username should never be
      // forced onto ChooseUsernameScreen again.
      resolvedHasSetupUsername = rawUsername.isNotEmpty;
    }

    return UserModel(
      uid: json['uid'] ?? '',
      displayName: json['displayName'] ?? '',
      email: json['email'] ?? '',
      photoURL: json['photoURL'] ?? '',
      coverURL: json['coverURL'],
      username: rawUsername,
      bio: json['bio'] ?? '',
      pronouns: json['pronouns'],
      website: json['website'],
      isOnline: json['isOnline'] ?? false,
      lastSeen: parseDateTime(json['lastSeen']),
      createdAt: parseDateTime(json['createdAt']),
      followers: List<String>.from(json['followers'] ?? []),
      following: List<String>.from(json['following'] ?? []),
      postsCount: json['postsCount'] ?? 0,
      fcmToken: json['fcmToken'],
      hasSetupUsername: resolvedHasSetupUsername,
      isVerified: json['isVerified'] ?? false,
      isBanned: json['isBanned'] ?? false,
      isAdmin: json['isAdmin'] ?? false,
      customBadgeText: json['customBadgeText'],
      customBadgeColor: json['customBadgeColor'],
      customBadgeIcon: json['customBadgeIcon'],
      profileSongId: json['profileSongId'],
      profileSongTitle: json['profileSongTitle'],
      profileSongArtist: json['profileSongArtist'],
      profileSongArtworkUrl: json['profileSongArtworkUrl'],
      profileSongClipStartMs: (json['profileSongClipStartMs'] as num?)?.toInt() ?? 0,
    );
  }
}
