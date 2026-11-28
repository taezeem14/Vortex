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
        .where('expiresAt', isGreaterThan: Timestamp.fromDate(DateTime.now()))
        .orderBy('expiresAt', descending: true)
        .limit(60)
        .snapshots()
        .map((snap) {
      final now = DateTime.now();
      final notes = <NoteModel>[];
      for (final d in snap.docs) {
        try {
          final n = NoteModel.fromJson(d.data(), docId: d.id);
          if (n.expiresAt.isAfter(now)) notes.add(n);
        } catch (_) {}
      }
      notes.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return notes;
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
      try {
        final note = NoteModel.fromJson(doc.data()!, docId: doc.id);
        if (note.isExpired) return null;
        return note;
      } catch (_) {
        return null;
      }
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
    if (authorId.isEmpty) return;
    await _firestore
        .collection(FirestoreCollections.notes)
        .doc(authorId)
        .delete();
  }

  Future<void> toggleLikeNote(String noteAuthorId, String likerUid) async {
    if (noteAuthorId.isEmpty || likerUid.isEmpty) return;
    final ref = _firestore.collection(FirestoreCollections.notes).doc(noteAuthorId);
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) return;
      final raw = snap.data()?['likes'];
      final likes = raw is Iterable ? raw.whereType<String>().toList() : <String>[];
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
    if (note.authorId.isEmpty || senderUid.isEmpty || senderUid == note.authorId) {
      return;
    }
    final chatRepo = ChatRepository(firestore: _firestore);
    final messageRepo = MessageRepository(firestore: _firestore);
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
