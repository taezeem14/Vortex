import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/post_model.dart';

class FeedState {
  final List<PostModel> posts;
  final bool isLoading;
  final bool hasMore;
  final DocumentSnapshot? lastDoc;

  const FeedState({
    required this.posts,
    required this.isLoading,
    required this.hasMore,
    this.lastDoc,
  });

  factory FeedState.initial() {
    return const FeedState(
      posts: [],
      isLoading: false,
      hasMore: true,
      lastDoc: null,
    );
  }

  FeedState copyWith({
    List<PostModel>? posts,
    bool? isLoading,
    bool? hasMore,
    DocumentSnapshot? lastDoc,
    bool clearLastDoc = false,
  }) {
    return FeedState(
      posts: posts ?? this.posts,
      isLoading: isLoading ?? this.isLoading,
      hasMore: hasMore ?? this.hasMore,
      lastDoc: clearLastDoc ? null : (lastDoc ?? this.lastDoc),
    );
  }

  @override
  String toString() {
    return 'FeedState(posts: ${posts.length}, isLoading: $isLoading, hasMore: $hasMore, lastDoc: $lastDoc)';
  }
}
