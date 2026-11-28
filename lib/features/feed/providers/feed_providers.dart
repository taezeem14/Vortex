import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/post_repository.dart';
import '../models/post_model.dart';
import '../../auth/providers/auth_providers.dart';

final postRepositoryProvider = Provider<PostRepository>((ref) {
  return PostRepository();
});

final feedPostsProvider = StreamProvider.autoDispose<List<PostModel>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const []);
  return ref.watch(postRepositoryProvider).getFeedStream();
});

final recommendedFeedProvider = StreamProvider.autoDispose<List<PostModel>>((ref) {
  final feedAsync = ref.watch(feedPostsProvider);
  final currentUserDoc = ref.watch(currentUserDocProvider).value;

  return feedAsync.when(
    data: (posts) {
      if (currentUserDoc == null || posts.isEmpty) {
        return Stream.value(posts);
      }

      final following = currentUserDoc.following;
      final now = DateTime.now();

      final scoredPosts = posts.map((post) {
        double score = 0.0;
        final ageHours = now.difference(post.createdAt).inHours.clamp(0, 10000);
        if (ageHours < 48) {
          score += (48 - ageHours) / 3.2;
        }
        if (following.contains(post.authorId)) {
          score += 20.0;
        }
        final likesScore = post.likesCount / 2.0;
        score += likesScore > 10.0 ? 10.0 : likesScore;
        if (post.authorId == 'memebot') {
          score += 5.0;
        }
        return MapEntry(post, score);
      }).toList();

      scoredPosts.sort((a, b) => b.value.compareTo(a.value));
      return Stream.value(scoredPosts.map((entry) => entry.key).toList());
    },
    loading: () => const Stream.empty(),
    error: (err, stack) => Stream.error(err, stack),
  );
});

final followingFeedProvider = StreamProvider.autoDispose<List<PostModel>>((ref) {
  final feedAsync = ref.watch(feedPostsProvider);
  final currentUserDocAsync = ref.watch(currentUserDocProvider);

  if (feedAsync.isLoading || currentUserDocAsync.isLoading) {
    return const Stream.empty();
  }

  return feedAsync.when(
    data: (posts) {
      final currentUserDoc = currentUserDocAsync.value;
      if (currentUserDoc == null) {
        return Stream.value(const <PostModel>[]);
      }
      final following = currentUserDoc.following;
      final followingPosts = posts.where((post) {
        return following.contains(post.authorId) ||
            post.authorId == currentUserDoc.uid ||
            post.authorId == 'memebot';
      }).toList();
      return Stream.value(followingPosts);
    },
    loading: () => const Stream.empty(),
    error: (err, stack) => Stream.error(err, stack),
  );
});

final userPostsProvider = StreamProvider.autoDispose.family<List<PostModel>, String>((ref, userId) {
  final user = ref.watch(authStateProvider).value;
  if (user == null || userId.isEmpty) return Stream.value(const []);
  return ref.watch(postRepositoryProvider).getUserPostsStream(userId);
});

final userBookmarksProvider = StreamProvider.autoDispose.family<List<String>, String>((ref, userId) {
  final user = ref.watch(authStateProvider).value;
  if (user == null || userId.isEmpty) return Stream.value(const []);
  return ref.watch(postRepositoryProvider).getBookmarkedPostIdsStream(userId);
});

final userBookmarkedPostsProvider = StreamProvider.autoDispose.family<List<PostModel>, String>((ref, userId) {
  final user = ref.watch(authStateProvider).value;
  if (user == null || userId.isEmpty) return Stream.value(const []);
  return ref.watch(postRepositoryProvider).getBookmarkedPostsStream(userId);
});

final likedPostsProvider = StreamProvider.autoDispose.family<List<PostModel>, String>((ref, userId) {
  final user = ref.watch(authStateProvider).value;
  if (user == null || userId.isEmpty) return Stream.value(const []);
  return ref.watch(postRepositoryProvider).getLikedPostsStream(userId);
});
