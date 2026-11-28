import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/services/supabase_storage_service.dart';
import '../../music/models/song_model.dart';
import '../models/reel_model.dart';

class ReelRepository {
  final FirebaseFirestore _firestore;

  ReelRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  Stream<List<ReelModel>> getReelsStream() {
    return _firestore
        .collection('reels')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => ReelModel.fromJson(doc.data())).toList());
  }

  Stream<List<ReelModel>> getUserReelsStream(String authorId) {
    return _firestore
        .collection('reels')
        .where('authorId', isEqualTo: authorId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => ReelModel.fromJson(doc.data())).toList());
  }

  Future<String> uploadVideo(File file, String storagePath) async {
    return await SupabaseStorageService.uploadFile(file, storagePath);
  }

  Future<void> createReel({
    required String authorId,
    required String videoURL,
    required String caption,
    SelectedMusicClip? music,
  }) async {
    final docRef = _firestore.collection('reels').doc();
    final reel = ReelModel(
      reelId: docRef.id,
      authorId: authorId,
      videoURL: videoURL,
      caption: caption,
      likes: [],
      commentsCount: 0,
      songId: music?.song.id,
      audioTrack: music?.song.title,
      audioArtist: music?.song.artist,
      audioArtworkUrl: music?.song.artworkUrl,
      clipStartMs: music?.clipStartMs ?? 0,
      createdAt: DateTime.now(),
    );
    await docRef.set(reel.toJson());
  }

  Future<void> toggleLikeReel(String reelId, String userId) async {
    final docRef = _firestore.collection('reels').doc(reelId);
    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(docRef);
      if (snap.exists) {
        final likes = List<String>.from(snap.data()?['likes'] ?? []);
        if (likes.contains(userId)) {
          likes.remove(userId);
        } else {
          likes.add(userId);
        }
        transaction.update(docRef, {'likes': likes});
      }
    });
  }

  Future<void> deleteReel(String reelId) async {
    await _firestore.collection('reels').doc(reelId).delete();
  }

  Stream<List<Map<String, dynamic>>> getReelCommentsStream(String reelId) {
    return _firestore
        .collection('reels')
        .doc(reelId)
        .collection('comments')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => {'commentId': doc.id, ...doc.data()}).toList());
  }

  Future<void> addReelComment({
    required String reelId,
    required String authorId,
    required String text,
  }) async {
    final commentDoc = _firestore.collection('reels').doc(reelId).collection('comments').doc();
    await commentDoc.set({
      'commentId': commentDoc.id,
      'authorId': authorId,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _firestore.collection('reels').doc(reelId).update({
      'commentsCount': FieldValue.increment(1),
    });
  }
}
