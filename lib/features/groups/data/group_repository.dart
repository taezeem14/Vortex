import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../../../core/constants/firestore_collections.dart';
import '../../chats/models/chat_model.dart';
import '../models/group_model.dart';

class GroupRepository {
  final FirebaseFirestore _firestore;
  final Uuid _uuid = const Uuid();

  GroupRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  Stream<GroupModel?> getGroupStream(String groupId) {
    return _firestore
        .collection(FirestoreCollections.groups)
        .doc(groupId)
        .snapshots()
        .map((doc) => doc.exists && doc.data() != null
            ? GroupModel.fromJson(doc.data()!)
            : null);
  }

  Future<GroupModel> createGroup({
    required String name,
    required String description,
    String? photoURL,
    required List<String> members,
    required String creatorUid,
  }) async {
    final groupId = _firestore.collection(FirestoreCollections.groups).doc().id;
    final inviteHash = _uuid.v4().substring(0, 8);

    final participants = [creatorUid, ...members];

    final group = GroupModel(
      groupId: groupId,
      name: name,
      description: description,
      photoURL: photoURL,
      members: participants,
      admins: [creatorUid],
      createdBy: creatorUid,
      inviteLink: inviteHash,
      settings: GroupSettings(
        onlyAdminsCanMessage: false,
        onlyAdminsCanEditInfo: true,
      ),
      createdAt: DateTime.now(),
    );

    await _firestore
        .collection(FirestoreCollections.groups)
        .doc(groupId)
        .set(group.toJson());

    final unreadMap = <String, int>{};
    for (var uid in participants) {
      unreadMap[uid] = 0;
    }

    final newChat = ChatModel(
      chatId: groupId,
      type: 'group',
      participants: participants,
      unreadCount: unreadMap,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      lastMessage: LastMessageModel(
        text: 'Group created',
        senderId: creatorUid,
        type: 'text',
        timestamp: DateTime.now(),
      ),
    );

    await _firestore
        .collection(FirestoreCollections.chats)
        .doc(groupId)
        .set(newChat.toJson());

    return group;
  }

  Future<void> updateGroupSettings(String groupId, GroupSettings settings) async {
    await _firestore
        .collection(FirestoreCollections.groups)
        .doc(groupId)
        .update({'settings': settings.toJson()});
  }

  Future<GroupModel?> joinGroupViaInvite(String inviteHash, String userUid) async {
    final query = await _firestore
        .collection(FirestoreCollections.groups)
        .where('inviteLink', isEqualTo: inviteHash)
        .limit(1)
        .get();

    if (query.docs.isEmpty) return null;

    final groupDoc = query.docs.first;
    final group = GroupModel.fromJson(groupDoc.data());

    if (!group.members.contains(userUid)) {
      final updatedMembers = [...group.members, userUid];
      
      final chatRef = _firestore.collection(FirestoreCollections.chats).doc(group.groupId);
      await _firestore.runTransaction((transaction) async {
        final chatSnap = await transaction.get(chatRef);
        
        // Move group doc update inside the transaction
        transaction.update(groupDoc.reference, {'members': updatedMembers});
        
        if (chatSnap.exists) {
          final unreadMap = Map<String, int>.from(chatSnap.data()?['unreadCount'] ?? {});
          unreadMap[userUid] = 0;
          transaction.update(chatRef, {
            'participants': updatedMembers,
            'unreadCount': unreadMap,
          });
        }
      });
    }

    return group;
  }

  Future<void> removeMember(String groupId, String memberUid) async {
    final docRef = _firestore.collection(FirestoreCollections.groups).doc(groupId);
    final chatRef = _firestore.collection(FirestoreCollections.chats).doc(groupId);

    await _firestore.runTransaction((transaction) async {
      // Firestore requires ALL reads before ANY writes inside a transaction.
      final groupSnap = await transaction.get(docRef);
      final chatSnap = await transaction.get(chatRef);

      if (groupSnap.exists) {
        final members = List<String>.from(groupSnap.data()?['members'] ?? []);
        final admins = List<String>.from(groupSnap.data()?['admins'] ?? []);
        members.remove(memberUid);
        admins.remove(memberUid);

        transaction.update(docRef, {
          'members': members,
          'admins': admins,
        });

        if (chatSnap.exists) {
          final unreadMap = Map<String, int>.from(chatSnap.data()?['unreadCount'] ?? {});
          unreadMap.remove(memberUid);
          transaction.update(chatRef, {
            'participants': members,
            'unreadCount': unreadMap,
          });
        }
      }
    });
  }

  Future<void> toggleAdminStatus(String groupId, String memberUid, bool makeAdmin) async {
    final docRef = _firestore.collection(FirestoreCollections.groups).doc(groupId);

    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(docRef);
      if (snap.exists) {
        final admins = List<String>.from(snap.data()?['admins'] ?? []);
        if (makeAdmin && !admins.contains(memberUid)) {
          admins.add(memberUid);
        } else if (!makeAdmin) {
          admins.remove(memberUid);
        }
        transaction.update(docRef, {'admins': admins});
      }
    });
  }
}
