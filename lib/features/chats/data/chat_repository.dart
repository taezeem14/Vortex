import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/constants/firestore_collections.dart';
import '../../../core/services/offline_cache_service.dart';
import '../models/chat_model.dart';

class ChatRepository {
  final FirebaseFirestore _firestore;

  ChatRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  Stream<List<ChatModel>> getChatsStream(String uid) async* {
    if (uid.isEmpty) {
      yield const [];
      return;
    }
    final cached = OfflineCacheService.getCachedChats();
    if (cached.isNotEmpty) {
      yield cached;
    }

    await for (final snapshot in _firestore
        .collection(FirestoreCollections.chats)
        .where('participants', arrayContains: uid)
        .snapshots()) {
      final chats = snapshot.docs.map((doc) => ChatModel.fromJson(doc.data())).toList();
      chats.sort((a, b) {
        final aTime = a.updatedAt ?? a.createdAt ?? DateTime(0);
        final bTime = b.updatedAt ?? b.createdAt ?? DateTime(0);
        return bTime.compareTo(aTime);
      });
      OfflineCacheService.cacheChats(chats);
      yield chats;
    }
  }

  /// Creates or returns the existing direct chat between two users without requiring
  /// a composite index and without creating duplicate rooms under concurrent taps.
  Future<ChatModel> createDirectChat(String currentUid, String recipientUid) async {
    final ids = [currentUid, recipientUid]..sort();
    final deterministicId = 'dm_${ids[0]}_${ids[1]}';
    final deterministicRef = _firestore.collection(FirestoreCollections.chats).doc(deterministicId);

    // 1. Check deterministic ID first.
    final directSnap = await deterministicRef.get();
    if (directSnap.exists && directSnap.data() != null) {
      return ChatModel.fromJson(directSnap.data()!);
    }

    // 2. Check existing legacy direct chats (single-field arrayContains index — zero composite index needed).
    final query = await _firestore
        .collection(FirestoreCollections.chats)
        .where('participants', arrayContains: currentUid)
        .get();

    for (final doc in query.docs) {
      final chat = ChatModel.fromJson(doc.data());
      if (chat.type == 'direct' &&
          chat.participants.contains(recipientUid) &&
          (currentUid == recipientUid || chat.participants.length == 2)) {
        return chat;
      }
    }

    // 3. Create deterministically so concurrent replies/messages converge on one room.
    final participants = currentUid == recipientUid ? [currentUid] : [currentUid, recipientUid];
    final unread = <String, int>{for (final uid in participants) uid: 0};
    final newChat = ChatModel(
      chatId: deterministicId,
      type: 'direct',
      participants: participants,
      unreadCount: unread,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    await deterministicRef.set(newChat.toJson());
    return newChat;
  }

  Future<ChatModel> createGroupChat({
    required String name,
    required List<String> members,
    required String creatorUid,
  }) async {
    final docRef = _firestore.collection(FirestoreCollections.chats).doc();
    final participants = <String>{creatorUid, ...members}.toList();
    final unread = <String, int>{for (final uid in participants) uid: 0};

    final newChat = ChatModel(
      chatId: docRef.id,
      type: 'group',
      participants: participants,
      unreadCount: unread,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    await docRef.set(newChat.toJson());
    return newChat;
  }

  Future<void> markChatAsRead(String chatId, String currentUid) async {
    if (chatId.isEmpty || currentUid.isEmpty) return;
    try {
      await _firestore.collection(FirestoreCollections.chats).doc(chatId).update({
        'unreadCount.$currentUid': 0,
      });
    } catch (_) {}
  }

  Future<void> updateChatTheme(String chatId, String themeKey) async {
    await _firestore.collection(FirestoreCollections.chats).doc(chatId).update({
      'themeKey': themeKey,
    });
  }

  Stream<Map<String, bool>> getTypingStream(String chatId) {
    if (chatId.isEmpty) return Stream.value(const {});
    return _firestore
        .collection(FirestoreCollections.typing)
        .doc(chatId)
        .snapshots()
        .map((doc) {
      if (!doc.exists || doc.data() == null) return <String, bool>{};
      final out = <String, bool>{};
      doc.data()!.forEach((k, v) {
        if (v is bool) out[k] = v;
      });
      return out;
    });
  }

  Future<void> setTypingState(String chatId, String uid, bool isTyping) async {
    if (chatId.isEmpty || uid.isEmpty) return;
    try {
      await _firestore
          .collection(FirestoreCollections.typing)
          .doc(chatId)
          .set({uid: isTyping}, SetOptions(merge: true));
    } catch (_) {}
  }
}
