import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import '../../features/feed/models/post_model.dart';
import '../../features/profile/models/user_model.dart';

/// Clean, 100% family-friendly SFW MemeBot service.
/// Pulls ONLY wholesome, clean, programming, and cute animal memes —
/// strictly excluding dankmemes, adult/18+, NSFW, and suggestive content.
class MemeBotService {
  static const String botUid = 'memebot';
  static bool _hasRunThisSession = false;
  static List<PostModel> _sessionFallbackMemes = [];

  /// Built-in fallback UserModel so `@memebot` posts and profile ALWAYS render
  /// even before `users/memebot` is written in Firestore.
  static UserModel get defaultBotUser => UserModel(
        uid: botUid,
        displayName: 'Vortex Memes',
        email: 'memebot@vortex.app',
        photoURL: 'https://api.dicebear.com/7.x/bottts-neutral/png?seed=VortexCleanBot&backgroundColor=5851db',
        username: 'memebot',
        bio: 'Daily clean, wholesome & tech memes ✨ Family-friendly vibes only.',
        isVerified: true,
        isAdmin: false,
        followers: const [],
        following: const [],
        postsCount: 12,
        createdAt: DateTime(2026, 1, 1),
      );

  /// Strictly SFW, wholesome, family-friendly meme subreddits ONLY.
  /// (`dankmemes`, `animemes`, `goodanimemes`, `AnimeFunny`, `Jujutsufolk` etc. are permanently removed.)
  static const List<String> cleanSubreddits = [
    'wholesomememes',
    'cleanmemes',
    'ProgrammerHumor',
    'MadeMeSmile',
    'FunnyAnimals',
    'catmemes',
    'dogmemes',
  ];

  /// Permanently banned subreddits whose old or incoming posts must never appear.
  static const Set<String> _bannedSubreddits = {
    'dankmemes',
    'animemes',
    'goodanimemes',
    'animefunny',
    'jujutsufolk',
    'comedyheaven',
    'shitposting',
    'holup',
    'cursedcomments',
    'hornyjail',
    'hentai',
    'ecchi',
    'nsfw',
    'nsfwanime',
    'rule34',
    'memes_of_the_dank',
    'darkhumorandmemes',
  };

  /// Strict substring & word-boundary blocklist for 18+, NSFW, suggestive, or offensive content.
  static const List<String> _strictBlockSubstrings = [
    '18+',
    'nsfw',
    'onlyfans',
    'porn',
    'hentai',
    'ecchi',
    'lewd',
    'waifu',
    'nude',
    'naked',
    'horny',
    'orgasm',
    'fetish',
    'bdsm',
    'milf',
    'dilf',
    'stepbro',
    'stepsis',
    'stepmom',
    'stepdad',
    'hookup',
    'tinder',
    'grindr',
    'lingerie',
    'bikini',
    'cleavage',
    'thighs',
    'boob',
    'tits',
    'tiddies',
    'booty',
    'penis',
    'vagina',
    'pussy',
    'dick',
    'cock',
    'boner',
    'erection',
    'masturbat',
    'fap',
    'no nut',
    'nutting',
    'virginity',
    'body count',
    'smash or pass',
    'thirst trap',
    'rule34',
    'rule 34',
    'r34',
    'incest',
    'rape',
    'pedophil',
    'slut',
    'whore',
    'bitch',
    'faggot',
    'cuck',
    'twink',
    'femboy',
    'dildo',
    'vibrator',
    'condom',
    'viagra',
    'brothel',
    'prostitut',
    'escort',
    'stripper',
    'sex ',
    ' sex',
    'sexual',
    'sexy',
    'kink',
    'dankmeme',
    'goodanimeme',
    'animeme',
  ];

  static final RegExp _strictWordRegex = RegExp(
    r'\b(sex|ass|cum|nut|nnn|nsfw|18|xxx|bra|panties|horny|lewd|dank)\b',
    caseSensitive: false,
  );

  /// Returns true ONLY if text is completely clean and family-friendly (SFW).
  static bool isSafeContent(String text) {
    final lower = text.toLowerCase();
    for (final blocked in _strictBlockSubstrings) {
      if (lower.contains(blocked)) return false;
    }
    if (_strictWordRegex.hasMatch(lower)) return false;
    return true;
  }

  /// Returns true if a PostModel (including legacy posts already in Firestore/Hive)
  /// came from `dankmemes` / 18+ subreddits or contains 18+/NSFW text and should be hidden.
  static bool shouldHidePost(PostModel post) {
    for (final tag in post.tags) {
      final cleanTag = tag.replaceFirst('#', '').trim().toLowerCase();
      if (_bannedSubreddits.contains(cleanTag)) return true;
      if (!isSafeContent(cleanTag)) return true;
    }
    if (post.authorId == botUid) {
      if (!isSafeContent(post.caption)) return true;
      final lowerCaption = post.caption.toLowerCase();
      for (final sub in _bannedSubreddits) {
        if (lowerCaption.contains('#$sub') || lowerCaption.contains('r/$sub')) {
          return true;
        }
      }
      if (post.mediaURLs.isEmpty || !_isValidDirectImageUrl(post.mediaURLs.first)) {
        return true;
      }
    }
    return false;
  }

  static bool _isValidDirectImageUrl(String url) {
    final lower = url.trim().toLowerCase();
    if (!lower.startsWith('https://')) return false;
    if (lower.contains('v.redd.it') || lower.contains('removed.png')) return false;
    final clean = lower.split('?').first;
    return clean.endsWith('.jpg') ||
        clean.endsWith('.jpeg') ||
        clean.endsWith('.png') ||
        clean.endsWith('.webp') ||
        clean.endsWith('.gif');
  }

  /// Returns cached/live fallback clean memes so the For You feed ALWAYS has clean memes
  /// even if Firestore security rules block client-side `authorId: 'memebot'` writes.
  static List<PostModel> getFallbackCleanMemes() {
    if (_sessionFallbackMemes.isNotEmpty) return _sessionFallbackMemes;
    if (Hive.isBoxOpen('feedCache')) {
      try {
        final raw = Hive.box('feedCache').get('clean_memebot_posts');
        if (raw is List && raw.isNotEmpty) {
          _sessionFallbackMemes = raw
              .whereType<Map>()
              .map((m) {
                final map = Map<String, dynamic>.from(m);
                if (map['createdAt'] is int) {
                  map['createdAt'] =
                      Timestamp.fromMillisecondsSinceEpoch(map['createdAt'] as int);
                }
                return PostModel.fromJson(map);
              })
              .where((p) => !shouldHidePost(p))
              .toList();
        }
      } catch (_) {}
    }
    return _sessionFallbackMemes;
  }

  /// Triggered once after authentication:
  /// 1. Purges any legacy `dankmemes` / 18+ bot posts if permitted.
  /// 2. Ensures `@memebot` profile exists (if permitted).
  /// 3. Fetches fresh, verified-clean SFW memes and writes to Firestore (with local Hive fallback).
  static Future<void> checkAndUploadDailyMeme({bool force = false}) async {
    if (_hasRunThisSession && !force) return;
    _hasRunThisSession = true;

    try {
      final firestore = FirebaseFirestore.instance;

      // 1. Seed/update MemeBot profile (non-fatal if Firestore rules restrict users/memebot)
      try {
        final botDoc = await firestore.collection('users').doc(botUid).get();
        if (!botDoc.exists) {
          await firestore.collection('users').doc(botUid).set({
            'uid': botUid,
            'displayName': 'Vortex Memes',
            'email': 'memebot@vortex.app',
            'photoURL': defaultBotUser.photoURL,
            'username': 'memebot',
            'bio': defaultBotUser.bio,
            'isVerified': true,
            'isAdmin': false,
            'isBanned': false,
            'followers': <String>[],
            'following': <String>[],
            'postsCount': 0,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
      } catch (e) {
        debugPrint('MemeBot: Bot user seed skipped ($e)');
      }

      // 2. Inspect existing memebot posts, purge legacy dankmemes/18+ posts if permitted,
      //    and count clean posts from today.
      int cleanPostsTodayCount = 0;
      final Set<String> existingUrls = {};

      try {
        final postsSnap = await firestore
            .collection('posts')
            .where('authorId', isEqualTo: botUid)
            .limit(80)
            .get();

        final now = DateTime.now();
        final startOfToday = DateTime(now.year, now.month, now.day);

        for (final doc in postsSnap.docs) {
          final post = PostModel.fromJson(doc.data());
          if (shouldHidePost(post)) {
            // Try deleting legacy dankmemes / 18+ bot post from Firestore (works for admins/permissive rules)
            try {
              await doc.reference.delete();
              debugPrint('MemeBot: Purged legacy unsafe post ${post.postId}');
            } catch (_) {}
            continue;
          }
          if (post.mediaURLs.isNotEmpty) {
            existingUrls.add(post.mediaURLs.first);
          }
          if (!post.createdAt.isBefore(startOfToday)) {
            cleanPostsTodayCount++;
          }
        }
      } catch (e) {
        debugPrint('MemeBot: Query existing posts warning: $e');
      }

      const int dailyTarget = 10;
      if (cleanPostsTodayCount >= dailyTarget && _sessionFallbackMemes.isNotEmpty) {
        return;
      }

      final int needed = (dailyTarget - cleanPostsTodayCount).clamp(4, dailyTarget);
      final List<PostModel> fetchedCleanPosts = [];
      final rng = Random();
      bool firestoreWriteBlocked = false;

      for (int attempt = 0; attempt < needed * 4 && fetchedCleanPosts.length < needed; attempt++) {
        final sub = cleanSubreddits[rng.nextInt(cleanSubreddits.length)];
        final uri = Uri.parse('https://meme-api.com/gimme/$sub');

        try {
          final response = await http.get(uri).timeout(const Duration(seconds: 7));
          if (response.statusCode != 200) continue;

          final data = json.decode(response.body);
          if (data is! Map<String, dynamic>) continue;

          final imageUrl = data['url']?.toString() ?? '';
          final title = (data['title']?.toString() ?? 'Wholesome Meme').trim();
          final returnedSub = (data['subreddit']?.toString() ?? sub).trim();
          final isNsfw = data['nsfw'] == true || data['over_18'] == true;
          final isSpoiler = data['spoiler'] == true;

          if (isNsfw || isSpoiler) continue;
          if (_bannedSubreddits.contains(returnedSub.toLowerCase())) continue;
          if (!_isValidDirectImageUrl(imageUrl)) continue;
          if (!isSafeContent(title) || !isSafeContent(returnedSub)) continue;
          if (existingUrls.contains(imageUrl)) continue;

          existingUrls.add(imageUrl);

          final postRef = firestore.collection('posts').doc();
          final createdAt = DateTime.now().subtract(Duration(minutes: fetchedCleanPosts.length * 7));
          final cleanPost = PostModel(
            postId: postRef.id,
            authorId: botUid,
            caption: '$title\n\n#memes #wholesome #$returnedSub',
            mediaURLs: [imageUrl],
            mediaType: 'image',
            likes: const [],
            likesCount: 0,
            commentsCount: 0,
            tags: ['memes', 'wholesome', returnedSub.toLowerCase()],
            createdAt: createdAt,
            isArchived: false,
          );

          fetchedCleanPosts.add(cleanPost);

          if (!firestoreWriteBlocked) {
            try {
              await postRef.set({
                'postId': postRef.id,
                'authorId': botUid,
                'caption': cleanPost.caption,
                'mediaURLs': cleanPost.mediaURLs,
                'mediaType': 'image',
                'likes': <String>[],
                'likesCount': 0,
                'commentsCount': 0,
                'tags': cleanPost.tags,
                'createdAt': FieldValue.serverTimestamp(),
                'isArchived': false,
              });
            } catch (writeErr) {
              // Live Firestore rules may restrict authorId != request.auth.uid;
              // keep collecting clean memes for seamless local/session injection!
              firestoreWriteBlocked = true;
              debugPrint('MemeBot: Using local SFW meme stream ($writeErr)');
            }
          }

          await Future.delayed(const Duration(milliseconds: 220));
        } catch (e) {
          debugPrint('MemeBot: Fetch skip ($e)');
        }
      }

      if (fetchedCleanPosts.isNotEmpty) {
        _sessionFallbackMemes = fetchedCleanPosts;
        if (Hive.isBoxOpen('feedCache')) {
          try {
            final serialized = fetchedCleanPosts.map((p) {
              final map = Map<String, dynamic>.from(p.toJson());
              if (map['createdAt'] is Timestamp) {
                map['createdAt'] = (map['createdAt'] as Timestamp).millisecondsSinceEpoch;
              }
              return map;
            }).toList();
            await Hive.box('feedCache').put('clean_memebot_posts', serialized);
          } catch (_) {}
        }
      }
    } catch (e) {
      debugPrint('MemeBot: Daily check error: $e');
    }
  }
}
