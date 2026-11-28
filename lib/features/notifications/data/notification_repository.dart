import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/constants/firestore_collections.dart';
import '../models/notification_model.dart';

class NotificationRepository {
  final FirebaseFirestore _firestore;

  NotificationRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  Future<void> createNotification(NotificationModel notification) async {
    final ref = _firestore.collection(FirestoreCollections.notifications).doc();
    final updated = notification.copyWith(notificationId: ref.id);
    await ref.set(updated.toJson());
  }

  Stream<List<NotificationModel>> getNotificationsStream(String receiverId) {
    return _firestore
        .collection(FirestoreCollections.notifications)
        .where('receiverId', isEqualTo: receiverId)
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((doc) => NotificationModel.fromJson(doc.data()))
            .toList());
  }

  Future<void> markAsRead(String notificationId) async {
    await _firestore
        .collection(FirestoreCollections.notifications)
        .doc(notificationId)
        .update({'isRead': true});
  }

  Future<void> deleteNotification(String notificationId) async {
    await _firestore
        .collection(FirestoreCollections.notifications)
        .doc(notificationId)
        .delete();
  }

  Future<void> clearNotifications(String receiverId) async {
    final snap = await _firestore
        .collection(FirestoreCollections.notifications)
        .where('receiverId', isEqualTo: receiverId)
        .get();
    
    final batch = _firestore.batch();
    for (var doc in snap.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }
}
