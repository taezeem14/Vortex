import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/constants/firestore_collections.dart';
import '../../chats/data/chat_repository.dart';
import '../../chats/data/message_repository.dart';
import '../../music/models/song_model.dart';
import '../models/note_model.dart';

class NoteRepository {
  final FirebaseFirestore _firestore;

  NoteRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Stream all non-expired 24h notes across the network.
  Stream<List<NoteModel>> watchActiveNotes() {
    return _firestore
        .collection(FirestoreCollections.notes)
        .orderBy('createdAt', descending: true)
        .limit(60)
        .snapshots()
        .map((snap) {
      final now = DateTime.now();
      return snap.docs
          .map((d) => NoteModel.fromJson(d.data()))
          .where((n) => n.expiresAt.isAfter(now))
          .toList();
    });
  }

  /// Stream a single user's current active note.
  Stream<NoteModel?> watchUserNote(String userId) {
    if (userId.isEmpty) return Stream.value(null);
    return _firestore
        .collection(FirestoreCollections.notes)
        .doc(userId)
        .snapshots()
        .map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      final note = NoteModel.fromJson(doc.data()!);
      if (note.isExpired) return null;
      return note;
    });
  }

  /// Publish or replace the user's 24-hour Instagram Note (text and/or Sine music track).
  Future<void> publishNote({
    required String authorId,
    required String text,
    SelectedMusicClip? music,
    String audience = 'followers',
  }) async {
    final now = DateTime.now();
    final note = NoteModel(
      noteId: authorId,
      authorId: authorId,
      text: text.trim(),
      songId: music?.song.id,
      songTitle: music?.song.title,
      songArtist: music?.song.artist,
      songArtworkUrl: music?.song.artworkUrl,
      songStreamUrl: music?.song.streamUrl,
      songDurationMs: music?.song.duration.inMilliseconds ?? 180000,
      clipStartMs: music?.clipStartMs ?? 0,
      clipDurationMs: music?.clipDurationMs ?? 30000,
      lyricsSnippet: music?.lyricsSnippet,
      audience: audience,
      likes: const [],
      createdAt: now,
      expiresAt: now.add(const Duration(hours: 24)),
    );

    await _firestore
        .collection(FirestoreCollections.notes)
        .doc(authorId)
        .set(note.toJson());
  }

  Future<void> deleteNote(String authorId) async {
    await _firestore
        .collection(FirestoreCollections.notes)
        .doc(authorId)
        .delete();
  }

  Future<void> toggleLikeNote(String noteAuthorId, String likerUid) async {
    final ref = _firestore.collection(FirestoreCollections.notes).doc(noteAuthorId);
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) return;
      final likes = List<String>.from(snap.data()?['likes'] ?? []);
      if (likes.contains(likerUid)) {
        likes.remove(likerUid);
      } else {
        likes.add(likerUid);
      }
      tx.update(ref, {'likes': likes});
    });
  }

  Future<void> replyToNoteAsDm({
    required NoteModel note,
    required String senderUid,
    required String replyText,
  }) async {
    final chatRepo = ChatRepository();
    final messageRepo = MessageRepository();
    final chat = await chatRepo.createDirectChat(senderUid, note.authorId);

    final noteSummary = note.hasMusic
        ? '🎵 ${note.songTitle}${note.text.isNotEmpty ? ' — "${note.text}"' : ''}'
        : '"${note.text}"';

    await messageRepo.sendMessage(
      chatId: chat.chatId,
      senderId: senderUid,
      text: 'Replied to your note ($noteSummary):\n$replyText',
    );
  }
}
