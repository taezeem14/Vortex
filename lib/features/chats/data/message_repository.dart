import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/constants/firestore_collections.dart';
import '../../../core/services/supabase_storage_service.dart';
import '../models/message_model.dart';
import '../models/chat_model.dart';

class MessageRepository {
  final FirebaseFirestore _firestore;

  MessageRepository({
    FirebaseFirestore? firestore,
  })  : _firestore = firestore ?? FirebaseFirestore.instance;

  Stream<List<MessageModel>> getMessagesStream(String chatId) {
    return _firestore
        .collection(FirestoreCollections.chats)
        .doc(chatId)
        .collection(FirestoreCollections.messages)
        .orderBy('timestamp', descending: false)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => MessageModel.fromJson(doc.data()))
            .toList());
  }

  Future<void> sendMessage({
    required String chatId,
    required String senderId,
    String? text,
    String? mediaURL,
    String? mediaType,
    String? replyTo,
    String? messageId,
  }) async {
    final messageDocRef = _firestore
        .collection(FirestoreCollections.chats)
        .doc(chatId)
        .collection(FirestoreCollections.messages)
        .doc(messageId);

    final newMessage = MessageModel(
      messageId: messageDocRef.id,
      senderId: senderId,
      text: text,
      mediaURL: mediaURL,
      mediaType: mediaType,
      status: 'sent',
      replyTo: replyTo,
      reactions: {},
      isDeleted: false,
      timestamp: DateTime.now(),
    );

    await messageDocRef.set(newMessage.toJson());

    final lastMsg = LastMessageModel(
      text: text ?? '[Attachment]',
      senderId: senderId,
      timestamp: DateTime.now(),
      type: mediaType ?? 'text',
    );

    final chatRef = _firestore.collection(FirestoreCollections.chats).doc(chatId);
    
    await _firestore.runTransaction((transaction) async {
      final chatSnap = await transaction.get(chatRef);
      if (chatSnap.exists) {
        final participants = List<String>.from(chatSnap.data()?['participants'] ?? []);
        final unreadMap = Map<String, int>.from(chatSnap.data()?['unreadCount'] ?? {});
        
        for (var uid in participants) {
          if (uid != senderId) {
            unreadMap[uid] = (unreadMap[uid] ?? 0) + 1;
          }
        }

        transaction.update(chatRef, {
          'lastMessage': lastMsg.toJson(),
          'updatedAt': FieldValue.serverTimestamp(),
          'unreadCount': unreadMap,
        });
      }
    });
  }

  Future<void> deleteMessage(String chatId, String messageId) async {
    final chatRef = _firestore.collection(FirestoreCollections.chats).doc(chatId);
    final msgRef = chatRef.collection(FirestoreCollections.messages).doc(messageId);
    final chatSnap = await chatRef.get();
    final batch = _firestore.batch();
    batch.update(msgRef, {
      'text': 'This message was deleted',
      'mediaURL': null,
      'mediaType': 'text',
      'isDeleted': true,
      'isPinned': false,
    });
    final pinned = chatSnap.data()?['pinnedMessage'];
    if (pinned is Map && pinned['messageId'] == messageId) {
      batch.update(chatRef, {'pinnedMessage': FieldValue.delete()});
    }
    await batch.commit();
  }

  Future<void> addMessageReaction({
    required String chatId,
    required String messageId,
    required String uid,
    required String emoji,
  }) async {
    final docRef = _firestore
        .collection(FirestoreCollections.chats)
        .doc(chatId)
        .collection(FirestoreCollections.messages)
        .doc(messageId);

    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(docRef);
      if (snap.exists) {
        final rawReactions = snap.data()?['reactions'];
        final reactions = <String, List<String>>{};
        if (rawReactions is Map) {
          rawReactions.forEach((key, val) {
            if (val is Iterable) {
              reactions[key.toString()] = val.whereType<String>().toList();
            }
          });
        }

        final bool alreadyHadThisEmoji = reactions[emoji]?.contains(uid) ?? false;

        for (final list in reactions.values) {
          list.remove(uid);
        }

        if (!alreadyHadThisEmoji) {
          final list = reactions.putIfAbsent(emoji, () => <String>[]);
          list.add(uid);
        }

        reactions.removeWhere((_, list) => list.isEmpty);

        transaction.update(docRef, {'reactions': reactions});
      }
    });
  }

  Future<void> pinMessage(
    String chatId,
    MessageModel message, {
    String? pinnedByUid,
    String? senderName,
  }) async {
    final chatRef = _firestore.collection(FirestoreCollections.chats).doc(chatId);
    final messageRef = chatRef.collection(FirestoreCollections.messages).doc(message.messageId);
    final chatSnap = await chatRef.get();

    final pinnedData = {
      'messageId': message.messageId,
      'text': message.text ?? (message.mediaType != null ? '[${message.mediaType}]' : ''),
      'senderId': message.senderId,
      'senderName': senderName,
      'mediaType': message.mediaType,
      'pinnedAt': FieldValue.serverTimestamp(),
      'pinnedBy': pinnedByUid ?? message.senderId,
    };

    final batch = _firestore.batch();
    final prevPinned = chatSnap.data()?['pinnedMessage'];
    if (prevPinned is Map) {
      final prevId = prevPinned['messageId']?.toString();
      if (prevId != null && prevId.isNotEmpty && prevId != message.messageId) {
        batch.update(
          chatRef.collection(FirestoreCollections.messages).doc(prevId),
          {'isPinned': false},
        );
      }
    }
    batch.update(chatRef, {'pinnedMessage': pinnedData});
    batch.update(messageRef, {'isPinned': true});
    await batch.commit();
  }

  Future<void> unpinMessage(String chatId, [String? messageId]) async {
    final chatRef = _firestore.collection(FirestoreCollections.chats).doc(chatId);
    final batch = _firestore.batch();
    batch.update(chatRef, {'pinnedMessage': FieldValue.delete()});
    if (messageId != null) {
      final messageRef = _firestore
          .collection(FirestoreCollections.chats)
          .doc(chatId)
          .collection(FirestoreCollections.messages)
          .doc(messageId);
      batch.update(messageRef, {'isPinned': false});
    }
    await batch.commit();
  }

  Future<String> uploadMedia(File file, String path) async {
    try {
      return await SupabaseStorageService.uploadFile(file, path);
    } catch (e) {
      debugPrint('Error uploading file to Supabase: $e');
      rethrow;
    }
  }

  Future<void> editMessage({
    required String chatId,
    required String messageId,
    required String newText,
  }) async {
    final messageDocRef = _firestore
        .collection(FirestoreCollections.chats)
        .doc(chatId)
        .collection(FirestoreCollections.messages)
        .doc(messageId);

    await messageDocRef.update({
      'text': newText,
      'editedAt': FieldValue.serverTimestamp(),
    });

    // Update last message if it matches this message ID (latest message)
    final chatRef = _firestore.collection(FirestoreCollections.chats).doc(chatId);
    final chatDoc = await chatRef.get();
    if (chatDoc.exists) {
      final data = chatDoc.data();
      final pinned = data?['pinnedMessage'];
      if (pinned is Map && pinned['messageId'] == messageId) {
        await chatRef.update({'pinnedMessage.text': newText});
      }
      final lastMsgData = data?['lastMessage'];
      if (lastMsgData != null) {
        final latestMsgs = await _firestore
            .collection(FirestoreCollections.chats)
            .doc(chatId)
            .collection(FirestoreCollections.messages)
            .orderBy('timestamp', descending: true)
            .limit(1)
            .get();
        if (latestMsgs.docs.isNotEmpty && latestMsgs.docs.first.id == messageId) {
          await chatRef.update({
            'lastMessage.text': newText,
          });
        }
      }
    }
  }
}

