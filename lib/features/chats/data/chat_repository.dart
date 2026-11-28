import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/constants/firestore_collections.dart';
import '../../../core/services/offline_cache_service.dart';
import '../models/chat_model.dart';

class ChatRepository {
  final FirebaseFirestore _firestore;

  ChatRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  Stream<List<ChatModel>> getChatsStream(String uid) async* {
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

  Future<ChatModel> createDirectChat(String currentUid, String recipientUid) async {
    final query = await _firestore
        .collection(FirestoreCollections.chats)
        .where('type', isEqualTo: 'direct')
        .where('participants', arrayContains: currentUid)
        .get();

    for (var doc in query.docs) {
      final chat = ChatModel.fromJson(doc.data());
      if (chat.participants.contains(recipientUid)) {
        return chat;
      }
    }

    final docRef = _firestore.collection(FirestoreCollections.chats).doc();
    final newChat = ChatModel(
      chatId: docRef.id,
      type: 'direct',
      participants: [currentUid, recipientUid],
      unreadCount: {currentUid: 0, recipientUid: 0},
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    await docRef.set(newChat.toJson());
    return newChat;
  }

  Future<ChatModel> createGroupChat({
    required String name,
    required List<String> members,
    required String creatorUid,
  }) async {
    final docRef = _firestore.collection(FirestoreCollections.chats).doc();
    final participants = [creatorUid, ...members];
    final unread = <String, int>{for (var uid in participants) uid: 0};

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
    await _firestore.collection(FirestoreCollections.chats).doc(chatId).update({
      'unreadCount.$currentUid': 0,
    });
  }

  Future<void> updateChatTheme(String chatId, String themeKey) async {
    await _firestore.collection(FirestoreCollections.chats).doc(chatId).update({
      'themeKey': themeKey,
    });
  }

  Stream<Map<String, bool>> getTypingStream(String chatId) {
    return _firestore
        .collection(FirestoreCollections.typing)
        .doc(chatId)
        .snapshots()
        .map((doc) {
      if (!doc.exists || doc.data() == null) return {};
      return Map<String, bool>.from(doc.data()!);
    });
  }

  Future<void> setTypingState(String chatId, String uid, bool isTyping) async {
    await _firestore
        .collection(FirestoreCollections.typing)
        .doc(chatId)
        .set({uid: isTyping}, SetOptions(merge: true));
  }
}
