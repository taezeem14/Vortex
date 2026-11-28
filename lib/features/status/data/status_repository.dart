import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/constants/firestore_collections.dart';
import '../../../core/services/supabase_storage_service.dart';
import '../../../core/utils/image_utils.dart';
import '../../chats/data/chat_repository.dart';
import '../../chats/data/message_repository.dart';
import '../../music/models/song_model.dart';
import '../models/status_model.dart';

class StatusRepository {
  final FirebaseFirestore _firestore;

  StatusRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  Stream<List<StatusModel>> getUserStatusesStream(String uid) {
    if (uid.isEmpty) return Stream.value(const []);
    final now = DateTime.now();
    return _firestore
        .collection(FirestoreCollections.statuses)
        .doc(uid)
        .collection(FirestoreCollections.statusItems)
        .where('expiresAt', isGreaterThan: Timestamp.fromDate(now))
        .orderBy('expiresAt', descending: false)
        .snapshots()
        .map((snapshot) {
      final currentNow = DateTime.now();
      return snapshot.docs
          .map((doc) => StatusModel.fromJson(doc.data()))
          .where((s) => s.expiresAt.isAfter(currentNow))
          .toList();
    });
  }

  Stream<List<StatusModel>> getAllActiveStatuses() {
    final now = DateTime.now();
    return _firestore
        .collectionGroup(FirestoreCollections.statusItems)
        .where('expiresAt', isGreaterThan: Timestamp.fromDate(now))
        .snapshots()
        .map((snapshot) {
      final currentNow = DateTime.now();
      return snapshot.docs
          .map((doc) => StatusModel.fromJson(doc.data()))
          .where((s) => s.expiresAt.isAfter(currentNow))
          .toList();
    });
  }

  Future<void> createStatus({
    required String authorId,
    File? mediaFile,
    required String mediaType,
    String? caption,
    String? backgroundColor,
    bool isDoubleStatus = false,
    bool isCloseFriends = false,
    SelectedMusicClip? music,
  }) async {
    final docRef = _firestore
        .collection(FirestoreCollections.statuses)
        .doc(authorId)
        .collection(FirestoreCollections.statusItems)
        .doc();

    String mediaURL = '';
    if (mediaFile != null) {
      File? compressedFile;
      try {
        compressedFile = await ImageUtils.compressImage(mediaFile);
        final ext = compressedFile.path.toLowerCase().endsWith('.webp') ? 'webp' : 'jpg';
        mediaURL = await SupabaseStorageService.uploadFile(
          compressedFile,
          'status/${docRef.id}/media.$ext',
        );
      } finally {
        if (compressedFile != null && compressedFile.path != mediaFile.path) {
          try {
            if (await compressedFile.exists()) await compressedFile.delete();
          } catch (_) {}
        }
      }
    } else if (mediaType == 'text') {
      mediaURL = caption ?? '';
    }

    final newStatus = StatusModel(
      statusId: docRef.id,
      authorId: authorId,
      mediaURL: mediaURL,
      mediaType: mediaType,
      caption: caption,
      backgroundColor: backgroundColor,
      viewers: [],
      viewsCount: 0,
      likes: [],
      isCloseFriends: isCloseFriends,
      songId: music?.song.id,
      audioTrack: music?.song.title,
      audioArtist: music?.song.artist,
      audioArtworkUrl: music?.song.artworkUrl,
      clipStartMs: music?.clipStartMs ?? 0,
      createdAt: DateTime.now(),
      expiresAt: DateTime.now().add(Duration(hours: isDoubleStatus ? 48 : 24)),
    );

    await docRef.set(newStatus.toJson());
  }

  Future<void> deleteStatus({
    required String authorId,
    required String statusId,
  }) async {
    await _firestore
        .collection(FirestoreCollections.statuses)
        .doc(authorId)
        .collection(FirestoreCollections.statusItems)
        .doc(statusId)
        .delete();
  }

  Future<void> addViewToStatus({
    required String authorId,
    required String statusId,
    required String viewerUid,
  }) async {
    if (authorId.isEmpty || statusId.isEmpty || viewerUid.isEmpty || authorId == viewerUid) {
      return;
    }
    final docRef = _firestore
        .collection(FirestoreCollections.statuses)
        .doc(authorId)
        .collection(FirestoreCollections.statusItems)
        .doc(statusId);

    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(docRef);
      if (snap.exists) {
        final viewers = List<String>.from(snap.data()?['viewers'] ?? []);
        final viewerTimestamps = Map<String, dynamic>.from(snap.data()?['viewerTimestamps'] ?? {});
        if (!viewers.contains(viewerUid)) {
          viewers.add(viewerUid);
          viewerTimestamps[viewerUid] = Timestamp.now();
          transaction.update(docRef, {
            'viewers': viewers,
            'viewsCount': viewers.length,
            'viewerTimestamps': viewerTimestamps,
          });
        }
      }
    });
  }

  Future<void> toggleLikeStatus({
    required String authorId,
    required String statusId,
    required String uid,
  }) async {
    if (authorId.isEmpty || statusId.isEmpty || uid.isEmpty) return;
    final docRef = _firestore
        .collection(FirestoreCollections.statuses)
        .doc(authorId)
        .collection(FirestoreCollections.statusItems)
        .doc(statusId);

    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(docRef);
      if (!snap.exists) return;
      final likes = List<String>.from(snap.data()?['likes'] ?? []);
      if (likes.contains(uid)) {
        likes.remove(uid);
      } else {
        likes.add(uid);
      }
      transaction.update(docRef, {'likes': likes});
    });
  }

  Future<void> sendStoryReactionAsMessage({
    required String authorId,
    required String senderId,
    required String emoji,
    required StatusModel status,
  }) async {
    if (authorId.isEmpty || senderId.isEmpty || authorId == senderId) return;
    final chatRepo = ChatRepository(firestore: _firestore);
    final messageRepo = MessageRepository(firestore: _firestore);
    final chat = await chatRepo.createDirectChat(senderId, authorId);

    final captionText = status.caption != null && status.caption!.isNotEmpty ? ' "${status.caption}"' : '';
    final text = '$emoji Reacted to your story$captionText';

    await messageRepo.sendMessage(
      chatId: chat.chatId,
      senderId: senderId,
      text: text,
      mediaURL: status.mediaURL.startsWith('http') ? status.mediaURL : null,
      mediaType: status.mediaURL.startsWith('http') ? status.mediaType : null,
    );
  }

  Future<void> sendStoryReplyAsMessage({
    required String authorId,
    required String senderId,
    required String replyText,
    required StatusModel status,
  }) async {
    if (authorId.isEmpty || senderId.isEmpty || authorId == senderId) return;
    final chatRepo = ChatRepository(firestore: _firestore);
    final messageRepo = MessageRepository(firestore: _firestore);
    final chat = await chatRepo.createDirectChat(senderId, authorId);

    await messageRepo.sendMessage(
      chatId: chat.chatId,
      senderId: senderId,
      text: 'Replied to your story: $replyText',
    );
  }

  Future<void> saveStoryToHighlight({
    required String authorId,
    required String title,
    required StatusModel status,
  }) async {
    final highlightRef = _firestore
        .collection(FirestoreCollections.users)
        .doc(authorId)
        .collection(FirestoreCollections.highlights)
        .doc();

    await highlightRef.set({
      'highlightId': highlightRef.id,
      'title': title.trim().isNotEmpty ? title.trim() : 'Highlight',
      'coverUrl': status.mediaType == 'image' ? status.mediaURL : '',
      'mediaType': status.mediaType,
      'mediaURL': status.mediaURL,
      'caption': status.caption,
      'backgroundColor': status.backgroundColor,
      'audioTrack': status.audioTrack,
      'audioArtist': status.audioArtist,
      'audioArtworkUrl': status.audioArtworkUrl,
      'songId': status.songId,
      'clipStartMs': status.clipStartMs,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
