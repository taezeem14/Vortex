import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/constants/firestore_collections.dart';
import '../models/user_model.dart';

class UserRepository {
  final FirebaseFirestore _firestore;

  UserRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  Stream<UserModel?> getUserStream(String uid) {
    return _firestore
        .collection(FirestoreCollections.users)
        .doc(uid)
        .snapshots()
        .map((doc) => doc.exists && doc.data() != null ? UserModel.fromJson(doc.data()!) : null);
  }

  Future<UserModel?> getUser(String uid) async {
    final doc = await _firestore.collection(FirestoreCollections.users).doc(uid).get();
    if (!doc.exists || doc.data() == null) return null;
    return UserModel.fromJson(doc.data()!);
  }

  Future<void> updateUser(UserModel user) async {
    await _firestore
        .collection(FirestoreCollections.users)
        .doc(user.uid)
        .set(user.toJson(), SetOptions(merge: true));
  }

  Future<List<UserModel>> searchUsers(String query) async {
    final snap = await _firestore
        .collection(FirestoreCollections.users)
        .where('username', isGreaterThanOrEqualTo: query)
        .where('username', isLessThanOrEqualTo: '$query\uf8ff')
        .limit(20)
        .get();
    return snap.docs.map((doc) => UserModel.fromJson(doc.data())).toList();
  }

  Future<bool> checkUsernameUnique(String username, String currentUid) async {
    final query = await _firestore
        .collection(FirestoreCollections.users)
        .where('username', isEqualTo: username)
        .limit(1)
        .get();
    if (query.docs.isEmpty) return true;
    return query.docs.first.id == currentUid;
  }

  Future<void> followUser(String currentUid, String targetUid) async {
    final currentRef = _firestore.collection(FirestoreCollections.users).doc(currentUid);
    final targetRef = _firestore.collection(FirestoreCollections.users).doc(targetUid);
    
    await _firestore.runTransaction((transaction) async {
      final currentSnap = await transaction.get(currentRef);
      final targetSnap = await transaction.get(targetRef);
      
      if (currentSnap.exists && targetSnap.exists) {
        final following = List<String>.from(currentSnap.data()?['following'] ?? []);
        final followers = List<String>.from(targetSnap.data()?['followers'] ?? []);
        
        if (!following.contains(targetUid)) {
          following.add(targetUid);
          followers.add(currentUid);
          
          transaction.update(currentRef, {'following': following});
          transaction.update(targetRef, {'followers': followers});
        }
      }
    });
  }

  Future<void> unfollowUser(String currentUid, String targetUid) async {
    final currentRef = _firestore.collection(FirestoreCollections.users).doc(currentUid);
    final targetRef = _firestore.collection(FirestoreCollections.users).doc(targetUid);
    
    await _firestore.runTransaction((transaction) async {
      final currentSnap = await transaction.get(currentRef);
      final targetSnap = await transaction.get(targetRef);
      
      if (currentSnap.exists && targetSnap.exists) {
        final following = List<String>.from(currentSnap.data()?['following'] ?? []);
        final followers = List<String>.from(targetSnap.data()?['followers'] ?? []);
        
        if (following.contains(targetUid)) {
          following.remove(targetUid);
          followers.remove(currentUid);
          
          transaction.update(currentRef, {'following': following});
          transaction.update(targetRef, {'followers': followers});
        }
      }
    });
  }
}
