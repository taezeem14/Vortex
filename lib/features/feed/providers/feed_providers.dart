import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/post_repository.dart';
import '../models/post_model.dart';
import '../../auth/providers/auth_providers.dart';

final postRepositoryProvider = Provider<PostRepository>((ref) {
  return PostRepository();
});

final feedPostsProvider = StreamProvider<List<PostModel>>((ref) {
  return ref.watch(postRepositoryProvider).getFeedStream();
});

final recommendedFeedProvider = StreamProvider<List<PostModel>>((ref) {
  final feedAsync = ref.watch(feedPostsProvider);
  final currentUserDoc = ref.watch(currentUserDocProvider).value;

  return feedAsync.when(
    data: (posts) {
      if (currentUserDoc == null || posts.isEmpty) {
        return Stream.value(posts);
      }

      final following = currentUserDoc.following;
      
      final scoredPosts = posts.map((post) {
        double score = 0.0;

        // 1. Recency Score (up to 15 points)
        final ageHours = DateTime.now().difference(post.createdAt).inHours;
        if (ageHours < 48) {
          score += (48 - ageHours) / 3.2; // 0 to 15 points
        }

        // 2. Follow Status Boost (20 points)
        if (following.contains(post.authorId)) {
          score += 20.0;
        }

        // 3. Popularity Boost (up to 10 points)
        final likesScore = post.likesCount / 2.0;
        score += likesScore > 10.0 ? 10.0 : likesScore;

        // 4. MemeBot Boost (5 points)
        if (post.authorId == 'memebot') {
          score += 5.0;
        }

        return MapEntry(post, score);
      }).toList();

      scoredPosts.sort((a, b) => b.value.compareTo(a.value));
      final sortedPosts = scoredPosts.map((entry) => entry.key).toList();
      return Stream.value(sortedPosts);
    },
    loading: () => Stream.value(<PostModel>[]),
    error: (err, stack) => Stream.error(err, stack),
  );
});

final followingFeedProvider = StreamProvider<List<PostModel>>((ref) {
  final feedAsync = ref.watch(feedPostsProvider);
  final currentUserDoc = ref.watch(currentUserDocProvider).value;

  return feedAsync.when(
    data: (posts) {
      if (currentUserDoc == null) {
        return Stream.value(posts);
      }
      final following = currentUserDoc.following;
      final followingPosts = posts.where((post) {
        return following.contains(post.authorId) || 
               post.authorId == currentUserDoc.uid ||
               post.authorId == 'memebot';
      }).toList();
      return Stream.value(followingPosts);
    },
    loading: () => Stream.value(<PostModel>[]),
    error: (err, stack) => Stream.error(err, stack),
  );
});

final userPostsProvider = StreamProvider.family<List<PostModel>, String>((ref, userId) {
  return ref.watch(postRepositoryProvider).getUserPostsStream(userId);
});

final userBookmarksProvider = StreamProvider.family<List<String>, String>((ref, userId) {
  return ref.watch(postRepositoryProvider).getBookmarkedPostIdsStream(userId);
});

final userBookmarkedPostsProvider = StreamProvider.family<List<PostModel>, String>((ref, userId) {
  return ref.watch(postRepositoryProvider).getBookmarkedPostsStream(userId);
});

final likedPostsProvider = StreamProvider.family<List<PostModel>, String>((ref, userId) {
  return ref.watch(postRepositoryProvider).getLikedPostsStream(userId);
});
