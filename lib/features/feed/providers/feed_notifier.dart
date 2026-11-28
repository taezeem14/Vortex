import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../../core/constants/firestore_collections.dart';
import '../../auth/providers/auth_providers.dart';
import '../models/post_model.dart';
import 'feed_state.dart';

class FeedNotifier extends Notifier<FeedState> {
  late final FirebaseFirestore _firestore;

  @override
  FeedState build() {
    _firestore = FirebaseFirestore.instance;
    Future.microtask(() => fetchInitial());
    return FeedState.initial();
  }

  List<PostModel> _scoreAndSort(List<PostModel> posts, List<String> following) {
    final scored = posts.map((post) {
      double score = 0.0;
      final hoursOld = DateTime.now().difference(post.createdAt).inMinutes / 60.0;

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

  Future<void> fetchInitial() async {
    if (state.isLoading) return;

    state = state.copyWith(isLoading: true);

    // 1. Load from local Hive cache instantly
    try {
      final box = Hive.box('feedCache');
      final cachedList = box.get('cached_posts');
      if (cachedList != null && state.posts.isEmpty) {
        final cachedPosts = (cachedList as List).map((item) {
          final map = Map<String, dynamic>.from(item as Map);
          if (map['createdAt'] is int) {
            map['createdAt'] = Timestamp.fromMillisecondsSinceEpoch(map['createdAt'] as int);
          }
          return PostModel.fromJson(map);
        }).toList();
        state = state.copyWith(posts: cachedPosts);
      }
    } catch (e) {
      debugPrint('FeedNotifier: Error reading Hive cache: $e');
    }

    // 2. Fetch fresh first page from Firestore
    try {
      final currentUserDoc = ref.read(currentUserDocProvider).value;
      final following = currentUserDoc?.following ?? [];

      final query = _firestore
          .collection(FirestoreCollections.posts)
          .where('isArchived', isEqualTo: false)
          .orderBy('createdAt', descending: true)
          .limit(15);

      final snapshot = await query.get();

      if (snapshot.docs.isEmpty) {
        state = state.copyWith(
          posts: [],
          isLoading: false,
          hasMore: false,
          lastDoc: null,
        );
        return;
      }

      final posts = snapshot.docs
          .map((doc) => PostModel.fromJson(doc.data()))
          .toList();

      final sortedPosts = _scoreAndSort(posts, following);
      final lastDoc = snapshot.docs.last;
      final hasMore = snapshot.docs.length == 15;

      state = state.copyWith(
        posts: sortedPosts,
        lastDoc: lastDoc,
        hasMore: hasMore,
        isLoading: false,
      );

      // 3. Serialize and save the sorted first page to Hive cache
      try {
        final box = Hive.box('feedCache');
        final serializedList = sortedPosts.map((p) {
          final json = p.toJson();
          if (json['createdAt'] is Timestamp) {
            json['createdAt'] = (json['createdAt'] as Timestamp).millisecondsSinceEpoch;
          }
          return json;
        }).toList();
        await box.put('cached_posts', serializedList);
      } catch (e) {
        debugPrint('FeedNotifier: Error writing to Hive cache: $e');
      }
    } catch (e) {
      debugPrint('FeedNotifier: Error in fetchInitial: $e');
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> loadMore() async {
    if (state.isLoading || !state.hasMore || state.lastDoc == null) return;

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

      if (snapshot.docs.isEmpty) {
        state = state.copyWith(
          isLoading: false,
          hasMore: false,
        );
        return;
      }

      final posts = snapshot.docs
          .map((doc) => PostModel.fromJson(doc.data()))
          .toList();

      final sortedPosts = _scoreAndSort(posts, following);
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
      state = state.copyWith(isLoading: false);
    }
  }
}
