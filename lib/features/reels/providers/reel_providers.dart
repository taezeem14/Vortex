import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/reel_repository.dart';
import '../models/reel_model.dart';

final reelRepositoryProvider = Provider<ReelRepository>((ref) {
  return ReelRepository();
});

final reelsStreamProvider = StreamProvider.autoDispose<List<ReelModel>>((ref) {
  final authUser = ref.watch(authStateProvider).value;
  if (authUser == null) return Stream.value(const []);
  return ref.watch(reelRepositoryProvider).getReelsStream();
});

final userReelsProvider = StreamProvider.autoDispose.family<List<ReelModel>, String>((ref, authorId) {
  final authUser = ref.watch(authStateProvider).value;
  if (authUser == null || authorId.isEmpty) return Stream.value(const []);
  return ref.watch(reelRepositoryProvider).getUserReelsStream(authorId);
});
