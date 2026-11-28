import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/note_repository.dart';
import '../models/note_model.dart';

final noteRepositoryProvider = Provider<NoteRepository>((ref) {
  return NoteRepository();
});

final activeNotesProvider = StreamProvider.autoDispose<List<NoteModel>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const []);
  return ref.watch(noteRepositoryProvider).watchActiveNotes();
});

final userNoteProvider = StreamProvider.autoDispose.family<NoteModel?, String>((ref, userId) {
  final user = ref.watch(authStateProvider).value;
  if (user == null || userId.isEmpty) return Stream.value(null);
  return ref.watch(noteRepositoryProvider).watchUserNote(userId);
});
