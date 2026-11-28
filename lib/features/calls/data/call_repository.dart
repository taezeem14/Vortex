import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/constants/firestore_collections.dart';
import '../models/call_model.dart';

class CallRepository {
  final FirebaseFirestore _firestore;

  CallRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  Stream<CallModel?> getCallStream(String uid) {
    return _firestore
        .collection(FirestoreCollections.calls)
        .where('receiverId', isEqualTo: uid)
        .where('status', isEqualTo: 'dialled')
        .snapshots()
        .map((snapshot) {
          if (snapshot.docs.isEmpty) return null;
          return CallModel.fromJson(snapshot.docs.first.data());
        });
  }

  Future<CallModel?> getActiveIncomingCall(String uid) async {
    final snap = await _firestore
        .collection(FirestoreCollections.calls)
        .where('receiverId', isEqualTo: uid)
        .where('status', isEqualTo: 'dialled')
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    return CallModel.fromJson(snap.docs.first.data());
  }

  Stream<CallModel?> getCallDocStream(String callId) {
    return _firestore
        .collection(FirestoreCollections.calls)
        .doc(callId)
        .snapshots()
        .map((doc) => doc.exists && doc.data() != null
            ? CallModel.fromJson(doc.data()!)
            : null);
  }

  Future<void> makeCall(CallModel call) async {
    await _firestore
        .collection(FirestoreCollections.calls)
        .doc(call.callId)
        .set(call.toJson());
  }

  Future<void> acceptCall(String callId, Map<String, dynamic> sdpAnswer) async {
    await _firestore
        .collection(FirestoreCollections.calls)
        .doc(callId)
        .update({
          'status': 'accepted',
          'sdpAnswer': sdpAnswer,
        });
  }

  Future<void> endCall(String callId) async {
    await _firestore
        .collection(FirestoreCollections.calls)
        .doc(callId)
        .update({'status': 'ended'});
  }

  Future<void> rejectCall(String callId) async {
    await _firestore
        .collection(FirestoreCollections.calls)
        .doc(callId)
        .update({'status': 'rejected'});
  }

  Future<void> addIceCandidate(String callId, Map<String, dynamic> candidate, String name) async {
    await _firestore
        .collection(FirestoreCollections.calls)
        .doc(callId)
        .collection(FirestoreCollections.candidates)
        .add({
          'candidate': candidate,
          'senderName': name,
          'createdAt': FieldValue.serverTimestamp(),
        });
  }

  Stream<List<Map<String, dynamic>>> getIceCandidatesStream(String callId) {
    return _firestore
        .collection(FirestoreCollections.calls)
        .doc(callId)
        .collection(FirestoreCollections.candidates)
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snap) => snap.docs.map((doc) => doc.data()).toList());
  }
}
