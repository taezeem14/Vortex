import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/constants/firestore_collections.dart';
import '../../../core/services/meme_bot_service.dart';
import '../models/user_model.dart';

class UserRepository {
  final FirebaseFirestore _firestore;

  UserRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  Stream<UserModel?> getUserStream(String uid) {
    if (uid.isEmpty) return Stream.value(null);
    return _firestore
        .collection(FirestoreCollections.users)
        .doc(uid)
        .snapshots()
        .map((doc) {
      if (doc.exists && doc.data() != null) {
        return UserModel.fromJson(doc.data()!);
      }
      if (uid == MemeBotService.botUid) {
        return MemeBotService.defaultBotUser;
      }
      return null;
    });
  }

  Future<UserModel?> getUser(String uid) async {
    if (uid.isEmpty) return null;
    final doc = await _firestore.collection(FirestoreCollections.users).doc(uid).get();
    if (!doc.exists || doc.data() == null) {
      if (uid == MemeBotService.botUid) return MemeBotService.defaultBotUser;
      return null;
    }
    return UserModel.fromJson(doc.data()!);
  }

  Future<void> updateUser(UserModel user) async {
    await _firestore
        .collection(FirestoreCollections.users)
        .doc(user.uid)
        .set(user.toJson(), SetOptions(merge: true));
  }

  /// Partial update for editable profile fields only so followers, badges,
  /// admin flags, and ban status are never overwritten by a stale snapshot.
  Future<void> updateProfileFields(String uid, Map<String, dynamic> fields) async {
    if (uid.isEmpty || fields.isEmpty) return;
    await _firestore
        .collection(FirestoreCollections.users)
        .doc(uid)
        .update(fields);
  }

  Future<List<UserModel>> searchUsers(String query) async {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return const [];
    final snap = await _firestore
        .collection(FirestoreCollections.users)
        .where('username', isGreaterThanOrEqualTo: normalized)
        .where('username', isLessThanOrEqualTo: '$normalized\uf8ff')
        .limit(20)
        .get();
    final results = <UserModel>[];
    for (final doc in snap.docs) {
      try {
        results.add(UserModel.fromJson(doc.data()));
      } catch (_) {}
    }
    return results;
  }

  Future<bool> checkUsernameUnique(String username, String currentUid) async {
    final normalized = username.trim().toLowerCase();
    final query = await _firestore
        .collection(FirestoreCollections.users)
        .where('username', isEqualTo: normalized)
        .limit(1)
        .get();
    if (query.docs.isEmpty) return true;
    return query.docs.first.id == currentUid;
  }

  Future<void> followUser(String currentUid, String targetUid) async {
    if (currentUid.isEmpty || targetUid.isEmpty || currentUid == targetUid) return;
    final currentRef = _firestore.collection(FirestoreCollections.users).doc(currentUid);
    final targetRef = _firestore.collection(FirestoreCollections.users).doc(targetUid);

    final batch = _firestore.batch();
    batch.update(currentRef, {
      'following': FieldValue.arrayUnion([targetUid]),
    });
    batch.update(targetRef, {
      'followers': FieldValue.arrayUnion([currentUid]),
    });
    await batch.commit();
  }

  Future<void> unfollowUser(String currentUid, String targetUid) async {
    if (currentUid.isEmpty || targetUid.isEmpty || currentUid == targetUid) return;
    final currentRef = _firestore.collection(FirestoreCollections.users).doc(currentUid);
    final targetRef = _firestore.collection(FirestoreCollections.users).doc(targetUid);

    final batch = _firestore.batch();
    batch.update(currentRef, {
      'following': FieldValue.arrayRemove([targetUid]),
    });
    batch.update(targetRef, {
      'followers': FieldValue.arrayRemove([currentUid]),
    });
    await batch.commit();
  }
}
