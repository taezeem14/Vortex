import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class MemeBotService {
  static const String botUid = 'memebot';

  /// Check if the MemeBot user exists, create it if missing, and upload a daily meme if needed.
  static Future<void> checkAndUploadDailyMeme() async {
    try {
      final firestore = FirebaseFirestore.instance;

      // 1. Ensure MemeBot user document exists in Firestore
      final botDoc = await firestore.collection('users').doc(botUid).get();
      if (!botDoc.exists) {
        await firestore.collection('users').doc(botUid).set({
          'uid': botUid,
          'displayName': 'MemeBot 🤖',
          'email': 'memebot@vortex.app',
          'photoURL': 'https://api.dicebear.com/7.x/bottts/png?seed=MemeBot',
          'username': 'memebot',
          'bio': 'Gathering JJK, Dragon Ball, Anime, and funny memes from the internet daily!',
          'isVerified': true,
          'isAdmin': false,
          'followers': [],
          'following': [],
          'postsCount': 0,
          'createdAt': FieldValue.serverTimestamp(),
        });
        debugPrint('MemeBot: Seeded bot profile.');
      }

      // 2. Query posts by the bot to count today's uploads (filter in memory to avoid composite index requirements)
      final postsSnap = await firestore
          .collection('posts')
          .where('authorId', isEqualTo: botUid)
          .limit(100)
          .get();

      final now = DateTime.now();
      final startOfToday = DateTime(now.year, now.month, now.day);
      
      final todayPosts = postsSnap.docs.where((doc) {
        final createdAtData = doc.data()['createdAt'];
        if (createdAtData is Timestamp) {
          return createdAtData.toDate().isAfter(startOfToday);
        }
        return false;
      }).toList();

      final int postsTodayCount = todayPosts.length;
      debugPrint('MemeBot: Already uploaded $postsTodayCount memes today.');

      if (postsTodayCount >= 17) {
        debugPrint('MemeBot: Today\'s quota of 17 memes is already met. Skipping.');
        return;
      }

      final int memesToUpload = 17 - postsTodayCount;
      debugPrint('MemeBot: Planning to upload $memesToUpload memes to reach daily quota of 17.');

      // Keep track of media URLs posted in this run to avoid duplicates
      final Set<String> postedUrlsThisRun = {};
      int uploadedCount = 0;

      final subreddits = [
        'animemes',
        'goodanimemes',
        'Jujutsufolk',
        'Dragonballsuper',
        'memes',
        'dankmemes',
        'AnimeFunny',
        'comedyheaven',
        'Funny',
        'wholesomememes'
      ];

      for (int i = 0; i < memesToUpload * 3; i++) { // Loop up to triple target to handle potential safety/duplicate skips
        if (uploadedCount >= memesToUpload) break;

        final randomSub = subreddits[Random().nextInt(subreddits.length)];
        final memeUrl = Uri.parse('https://meme-api.com/gimme/$randomSub');
        
        try {
          final response = await http.get(memeUrl);
          if (response.statusCode == 200) {
            final data = json.decode(response.body);
            final imageUrl = data['url'] as String?;
            final title = data['title'] as String? ?? 'Daily Meme';
            final isNsfw = data['nsfw'] as bool? ?? false;
            final isSpoiler = data['spoiler'] as bool? ?? false;

            if (imageUrl != null && 
                !isNsfw && 
                !isSpoiler && 
                _isSafe(title) && 
                !postedUrlsThisRun.contains(imageUrl)) {
              postedUrlsThisRun.add(imageUrl);

              // Post the meme directly to the posts collection
              final postDoc = firestore.collection('posts').doc();
              await postDoc.set({
                'postId': postDoc.id,
                'authorId': botUid,
                'caption': '$title\n\n#memes #anime #$randomSub',
                'mediaURLs': [imageUrl],
                'mediaType': 'image',
                'likes': [],
                'likesCount': 0,
                'commentsCount': 0,
                'tags': ['memes', 'anime', randomSub],
                'createdAt': FieldValue.serverTimestamp(),
                'isArchived': false,
              });

              // Update MemeBot's postsCount
              await firestore.collection('users').doc(botUid).update({
                'postsCount': FieldValue.increment(1),
              });

              uploadedCount++;
              debugPrint('MemeBot: Posted meme $uploadedCount/$memesToUpload from r/$randomSub.');

              // Brief delay to prevent hitting API rate limits or spamming firestore
              await Future.delayed(const Duration(milliseconds: 500));
            }
          }
        } catch (e) {
          debugPrint('MemeBot: Error uploading on iteration $i: $e');
        }
      }

      debugPrint('MemeBot: Execution complete. Successfully posted $uploadedCount memes.');
    } catch (e) {
      debugPrint('MemeBot: Error executing daily update: $e');
    }
  }

  static bool _isSafe(String title) {
    final lowercaseTitle = title.toLowerCase();
    
    // Strict blocklist for NSFW, lgbt/gay tags, and other inappropriate concepts
    final blocklist = [
      'gay', 'lesbian', 'queer', 'lgbt', 'pride', 'homosexual', 'transgender', 'bisexual',
      'nsfw', 'porn', 'sex', 'naked', 'sexy', 'hentai', 'ecchi', 'lewd', 'nude', 'fetish',
      'kink', 'horny', 'orgasm', 'penis', 'vagina', 'boob', 'tits', 'asshole', 'faggot', 'rape',
      'pedophile', 'sexual', 'cock', 'pussy', 'slut', 'whore', 'strip', 'cuckold', 'twink', 'fap', 'masturbate'
    ];
    
    for (final keyword in blocklist) {
      if (lowercaseTitle.contains(keyword)) {
        return false;
      }
    }
    return true;
  }
}

