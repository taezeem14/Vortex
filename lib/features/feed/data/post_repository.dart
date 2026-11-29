import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/constants/firestore_collections.dart';
import '../../../core/services/meme_bot_service.dart';
import '../../../core/services/offline_cache_service.dart';
import '../../../core/services/supabase_storage_service.dart';
import '../../../core/utils/image_utils.dart';
import '../../music/models/song_model.dart';
import '../models/comment_model.dart';
import '../models/post_model.dart';

class PostRepository {
  final FirebaseFirestore _firestore;

  PostRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  Stream<List<PostModel>> getFeedStream() async* {
    final cached = OfflineCacheService.getCachedPosts()
        .where((p) => !MemeBotService.shouldHidePost(p))
        .toList();
    if (cached.isNotEmpty) {
      yield cached;
    }

    await for (final snapshot in _firestore
        .collection(FirestoreCollections.posts)
        .where('isArchived', isEqualTo: false)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()) {
      final posts = snapshot.docs
          .map((doc) => PostModel.fromJson(doc.data()))
          .where((p) => !MemeBotService.shouldHidePost(p))
          .toList();
      final hasBot = posts.any((p) => p.authorId == MemeBotService.botUid);
      final combined = <PostModel>[
        ...posts,
        if (!hasBot) ...MemeBotService.getFallbackCleanMemes().take(6),
      ];
      OfflineCacheService.cachePosts(combined);
      yield combined;
    }
  }

  Stream<List<PostModel>> getUserPostsStream(String authorId) {
    if (authorId.isEmpty) return Stream.value(const []);
    return _firestore
        .collection(FirestoreCollections.posts)
        .where('authorId', isEqualTo: authorId)
        .where('isArchived', isEqualTo: false)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => PostModel.fromJson(doc.data()))
          .where((p) => !MemeBotService.shouldHidePost(p))
          .toList();
      if (list.isEmpty && authorId == MemeBotService.botUid) {
        return MemeBotService.getFallbackCleanMemes();
      }
      return list;
    });
  }

  Future<void> createPost({
    required String authorId,
    required String caption,
    required List<File> mediaFiles,
    required String mediaType,
    String? location,
    List<String> tags = const [],
    SelectedMusicClip? music,
    bool hideLikeCount = false,
    bool commentsDisabled = false,
  }) async {
    final docRef = _firestore.collection(FirestoreCollections.posts).doc();
    final List<String> mediaURLs = [];

    for (int i = 0; i < mediaFiles.length; i++) {
      final file = mediaFiles[i];
      File? compressedFile;
      try {
        compressedFile = await ImageUtils.compressImage(file);
        final ext = compressedFile.path.toLowerCase().endsWith('.webp') ? 'webp' : 'jpg';
        final url = await SupabaseStorageService.uploadFile(
          compressedFile,
          'posts/${docRef.id}/$i.$ext',
        );
        mediaURLs.add(url);
      } finally {
        if (compressedFile != null && compressedFile.path != file.path) {
          try {
            if (await compressedFile.exists()) await compressedFile.delete();
          } catch (_) {}
        }
      }
    }

    final newPost = PostModel(
      postId: docRef.id,
      authorId: authorId,
      caption: caption,
      mediaURLs: mediaURLs,
      mediaType: mediaType,
      likes: [],
      likesCount: 0,
      commentsCount: 0,
      tags: tags,
      location: location,
      createdAt: DateTime.now(),
      isArchived: false,
      songId: music?.song.id,
      audioTrack: music?.song.title,
      audioArtist: music?.song.artist,
      audioArtworkUrl: music?.song.artworkUrl,
      clipStartMs: music?.clipStartMs ?? 0,
      isTrendingAudio: music != null,
      hideLikeCount: hideLikeCount,
      commentsDisabled: commentsDisabled,
    );

    await docRef.set(newPost.toJson());

    final userRef = _firestore.collection(FirestoreCollections.users).doc(authorId);
    await _firestore.runTransaction((transaction) async {
      final userSnap = await transaction.get(userRef);
      if (userSnap.exists) {
        final currentCount = (userSnap.data()?['postsCount'] as num?)?.toInt() ?? 0;
        transaction.update(userRef, {'postsCount': currentCount + 1});
      }
    });
  }

  Future<void> toggleLikePost(String postId, String uid) async {
    final postRef = _firestore.collection(FirestoreCollections.posts).doc(postId);
    await _firestore.runTransaction((transaction) async {
      final postSnap = await transaction.get(postRef);
      if (postSnap.exists) {
        final likes = List<String>.from(postSnap.data()?['likes'] ?? []);
        if (likes.contains(uid)) {
          likes.remove(uid);
        } else {
          likes.add(uid);
        }
        transaction.update(postRef, {'likes': likes, 'likesCount': likes.length});
      }
    });
  }

  Future<List<PostModel>> searchPosts(String query) async {
    final lowercaseQuery = query.trim().replaceFirst('#', '').toLowerCase();
    if (lowercaseQuery.isEmpty) return [];
    final snap = await _firestore
        .collection(FirestoreCollections.posts)
        .where('isArchived', isEqualTo: false)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .get();

    final posts = snap.docs
        .map((doc) => PostModel.fromJson(doc.data()))
        .where((p) => !MemeBotService.shouldHidePost(p))
        .toList();
    return posts.where((post) {
      final captionMatch = post.caption.toLowerCase().contains(lowercaseQuery);
      final tagMatch = post.tags.any((tag) => tag.toLowerCase().contains(lowercaseQuery));
      final locationMatch = post.location?.toLowerCase().contains(lowercaseQuery) ?? false;
      final audioMatch = post.audioTrack?.toLowerCase().contains(lowercaseQuery) ?? false;
      return captionMatch || tagMatch || locationMatch || audioMatch;
    }).toList();
  }

  Stream<List<CommentModel>> getCommentsStream(String postId) {
    if (postId.isEmpty) return Stream.value(const []);
    return _firestore
        .collection(FirestoreCollections.posts)
        .doc(postId)
        .collection('comments')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => CommentModel.fromJson(doc.data())).toList());
  }

  Future<void> addComment({
    required String postId,
    required String authorId,
    required String authorName,
    required String authorPhoto,
    required String text,
  }) async {
    final postRef = _firestore.collection(FirestoreCollections.posts).doc(postId);
    final commentRef = postRef.collection('comments').doc();

    final newComment = CommentModel(
      commentId: commentRef.id,
      postId: postId,
      authorId: authorId,
      authorName: authorName,
      authorPhoto: authorPhoto,
      text: text,
      createdAt: DateTime.now(),
    );

    await _firestore.runTransaction((transaction) async {
      final postSnap = await transaction.get(postRef);
      if (postSnap.exists) {
        final currentCount = (postSnap.data()?['commentsCount'] as num?)?.toInt() ?? 0;
        transaction.set(commentRef, newComment.toJson());
        transaction.update(postRef, {'commentsCount': currentCount + 1});
      }
    });
  }

  Future<void> toggleBookmarkPost(String userId, String postId) async {
    if (userId.isEmpty || postId.isEmpty) return;
    final ref = _firestore.collection('users').doc(userId).collection('bookmarks').doc(postId);
    final doc = await ref.get();
    if (doc.exists) {
      await ref.delete();
    } else {
      await ref.set({'postId': postId, 'bookmarkedAt': FieldValue.serverTimestamp()});
    }
  }

  Stream<List<String>> getBookmarkedPostIdsStream(String userId) {
    if (userId.isEmpty) return Stream.value(const []);
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('bookmarks')
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => doc.id).toList());
  }

  Stream<List<PostModel>> getBookmarkedPostsStream(String userId) {
    if (userId.isEmpty) return Stream.value(const []);
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('bookmarks')
        .snapshots()
        .asyncMap((bookmarkSnap) async {
      final postIds = bookmarkSnap.docs.map((doc) => doc.id).toList();
      if (postIds.isEmpty) return [];

      final futures = postIds.map((id) => _firestore.collection(FirestoreCollections.posts).doc(id).get());
      final docs = await Future.wait(futures);

      final posts = docs
          .where((doc) => doc.exists && doc.data() != null)
          .map((doc) => PostModel.fromJson(doc.data()!))
          .where((post) => !post.isArchived)
          .toList();
      posts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return posts;
    });
  }

  Stream<List<PostModel>> getLikedPostsStream(String userId) {
    if (userId.isEmpty) return Stream.value(const []);
    return _firestore
        .collection(FirestoreCollections.posts)
        .where('likes', arrayContains: userId)
        .snapshots()
        .map((snapshot) {
      final posts = snapshot.docs
          .map((doc) => PostModel.fromJson(doc.data()))
          .where((post) => !post.isArchived)
          .toList();
      posts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return posts;
    });
  }

  Future<void> deletePost(String postId, String authorId) async {
    final postRef = _firestore.collection(FirestoreCollections.posts).doc(postId);
    final userRef = _firestore.collection(FirestoreCollections.users).doc(authorId);

    await _firestore.runTransaction((transaction) async {
      final userSnap = await transaction.get(userRef);
      transaction.delete(postRef);
      if (userSnap.exists) {
        final currentCount = (userSnap.data()?['postsCount'] as num?)?.toInt() ?? 0;
        transaction.update(userRef, {'postsCount': currentCount > 0 ? currentCount - 1 : 0});
      }
    });
  }
}
