import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/note_repository.dart';
import '../models/note_model.dart';

final noteRepositoryProvider = Provider<NoteRepository>((ref) {
  return NoteRepository();
});

final activeNotesProvider = StreamProvider<List<NoteModel>>((ref) {
  return ref.watch(noteRepositoryProvider).watchActiveNotes();
});

final userNoteProvider = StreamProvider.family<NoteModel?, String>((ref, userId) {
  return ref.watch(noteRepositoryProvider).watchUserNote(userId);
});
