import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../../core/constants/firestore_collections.dart';
import '../../../core/services/meme_bot_service.dart';
import '../../auth/providers/auth_providers.dart';
import '../models/post_model.dart';
import 'feed_state.dart';

class FeedNotifier extends Notifier<FeedState> {
  late FirebaseFirestore _firestore;
  int _fetchSeq = 0;

  @override
  FeedState build() {
    _firestore = FirebaseFirestore.instance;
    // Reset and re-fetch cleanly whenever the authenticated user changes.
    final uid = ref.watch(authStateProvider.select((s) => s.value?.uid));
    if (uid != null) {
      Future.microtask(() => fetchInitial(force: true));
    }
    return FeedState.initial();
  }

  List<PostModel> _scoreAndSort(List<PostModel> posts, List<String> following) {
    final now = DateTime.now();
    final scored = posts.map((post) {
      double score = 0.0;
      final hoursOld = (now.difference(post.createdAt).inMinutes / 60.0).clamp(0.0, double.infinity);

      // 1. Recency Score
      score += 1000.0 / (1.0 + hoursOld);

      // 2. Following boost
      if (following.contains(post.authorId)) {
        score += 500.0;
      }

      // 3. Popularity boost
      score += (post.likesCount * 15).clamp(0, 300).toDouble();

      // 4. Admin/Bot boost
      if (post.authorId == 'taezeem') {
        score += 600.0;
      } else if (post.authorId == 'memebot') {
        score += 200.0;
      }

      return MapEntry(post, score);
    }).toList();

    scored.sort((a, b) => b.value.compareTo(a.value));
    return scored.map((e) => e.key).toList();
  }

  Future<void> fetchInitial({bool force = false}) async {
    if (state.isLoading && !force) return;
    final seq = ++_fetchSeq;

    state = state.copyWith(isLoading: true);

    // 1. Load from local Hive cache instantly on cold start
    if (state.posts.isEmpty && Hive.isBoxOpen('feedCache')) {
      try {
        final box = Hive.box('feedCache');
        final cachedList = box.get('cached_posts');
        if (cachedList is List && cachedList.isNotEmpty) {
          final cachedPosts = cachedList
              .whereType<Map>()
              .map((item) {
                final map = Map<String, dynamic>.from(item);
                if (map['createdAt'] is int) {
                  map['createdAt'] = Timestamp.fromMillisecondsSinceEpoch(map['createdAt'] as int);
                }
                return PostModel.fromJson(map);
              })
              .where((p) => !MemeBotService.shouldHidePost(p))
              .toList();
          if (seq == _fetchSeq && cachedPosts.isNotEmpty) {
            state = state.copyWith(posts: cachedPosts);
          }
        }
      } catch (e) {
        debugPrint('FeedNotifier: Error reading Hive cache: $e');
      }
    }

    // 2. Fetch fresh first page from Firestore
    try {
      final currentUserDoc = ref.read(currentUserDocProvider).value;
      final following = currentUserDoc?.following ?? [];

      final query = _firestore
          .collection(FirestoreCollections.posts)
          .where('isArchived', isEqualTo: false)
          .orderBy('createdAt', descending: true)
          .limit(20);

      final snapshot = await query.get();
      if (seq != _fetchSeq) return;

      final firestorePosts = snapshot.docs
          .map((doc) => PostModel.fromJson(doc.data()))
          .where((p) => !MemeBotService.shouldHidePost(p))
          .toList();

      // Ensure clean SFW MemeBot posts are always available even if Firestore rules
      // prevented client-side bot writes, or trigger background refresh if empty.
      final hasCleanBotPost = firestorePosts.any((p) => p.authorId == MemeBotService.botUid);
      List<PostModel> mergedPosts = List<PostModel>.from(firestorePosts);
      if (!hasCleanBotPost) {
        var fallbackMemes = MemeBotService.getFallbackCleanMemes();
        if (fallbackMemes.isEmpty) {
          await MemeBotService.checkAndUploadDailyMeme(force: true);
          if (seq != _fetchSeq) return;
          fallbackMemes = MemeBotService.getFallbackCleanMemes();
        }
        final existingUrls = mergedPosts
            .expand((p) => p.mediaURLs)
            .toSet();
        for (final meme in fallbackMemes.take(6)) {
          if (meme.mediaURLs.isNotEmpty && !existingUrls.contains(meme.mediaURLs.first)) {
            mergedPosts.add(meme);
          }
        }
      }

      if (mergedPosts.isEmpty) {
        state = state.copyWith(
          posts: [],
          isLoading: false,
          hasMore: false,
          clearLastDoc: true,
        );
        if (Hive.isBoxOpen('feedCache')) {
          await Hive.box('feedCache').delete('cached_posts');
        }
        return;
      }

      final sortedPosts = _scoreAndSort(mergedPosts, following);
      final lastDoc = snapshot.docs.isNotEmpty ? snapshot.docs.last : null;
      final hasMore = snapshot.docs.length == 20;

      state = state.copyWith(
        posts: sortedPosts,
        lastDoc: lastDoc,
        hasMore: hasMore,
        isLoading: false,
      );

      // 3. Serialize and save the sorted first page to Hive cache
      if (Hive.isBoxOpen('feedCache')) {
        try {
          final box = Hive.box('feedCache');
          final serializedList = sortedPosts.map((p) {
            final json = Map<String, dynamic>.from(p.toJson());
            if (json['createdAt'] is Timestamp) {
              json['createdAt'] = (json['createdAt'] as Timestamp).millisecondsSinceEpoch;
            }
            return json;
          }).toList();
          await box.put('cached_posts', serializedList);
        } catch (e) {
          debugPrint('FeedNotifier: Error writing to Hive cache: $e');
        }
      }
    } catch (e) {
      debugPrint('FeedNotifier: Error in fetchInitial: $e');
      if (seq == _fetchSeq) {
        state = state.copyWith(isLoading: false);
      }
    }
  }

  Future<void> loadMore() async {
    if (state.isLoading || !state.hasMore || state.lastDoc == null) return;
    final seq = _fetchSeq;

    state = state.copyWith(isLoading: true);

    try {
      final currentUserDoc = ref.read(currentUserDocProvider).value;
      final following = currentUserDoc?.following ?? [];

      final query = _firestore
          .collection(FirestoreCollections.posts)
          .where('isArchived', isEqualTo: false)
          .orderBy('createdAt', descending: true)
          .startAfterDocument(state.lastDoc!)
          .limit(15);

      final snapshot = await query.get();
      if (seq != _fetchSeq) return;

      if (snapshot.docs.isEmpty) {
        state = state.copyWith(isLoading: false, hasMore: false);
        return;
      }

      final existingIds = state.posts.map((p) => p.postId).toSet();
      final freshPosts = snapshot.docs
          .map((doc) => PostModel.fromJson(doc.data()))
          .where((p) => !existingIds.contains(p.postId) && !MemeBotService.shouldHidePost(p))
          .toList();

      final sortedPosts = _scoreAndSort(freshPosts, following);
      final lastDoc = snapshot.docs.last;
      final hasMore = snapshot.docs.length == 15;

      state = state.copyWith(
        posts: [...state.posts, ...sortedPosts],
        lastDoc: lastDoc,
        hasMore: hasMore,
        isLoading: false,
      );
    } catch (e) {
      debugPrint('FeedNotifier: Error in loadMore: $e');
      if (seq == _fetchSeq) {
        state = state.copyWith(isLoading: false);
      }
    }
  }

  void removePost(String postId) {
    state = state.copyWith(
      posts: state.posts.where((p) => p.postId != postId).toList(),
    );
  }

  void updatePostLike(String postId, String uid, bool liked) {
    state = state.copyWith(
      posts: state.posts.map((p) {
        if (p.postId != postId) return p;
        final likes = List<String>.from(p.likes);
        if (liked && !likes.contains(uid)) {
          likes.add(uid);
        } else if (!liked) {
          likes.remove(uid);
        }
        return p.copyWith(likes: likes, likesCount: likes.length);
      }).toList(),
    );
  }

  void incrementCommentCount(String postId) {
    state = state.copyWith(
      posts: state.posts.map((p) {
        if (p.postId != postId) return p;
        return p.copyWith(commentsCount: p.commentsCount + 1);
      }).toList(),
    );
  }
}
