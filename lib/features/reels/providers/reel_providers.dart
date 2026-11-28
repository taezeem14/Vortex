import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/reel_repository.dart';
import '../models/reel_model.dart';

final reelRepositoryProvider = Provider<ReelRepository>((ref) {
  return ReelRepository();
});

final reelsStreamProvider = StreamProvider<List<ReelModel>>((ref) {
  return ref.watch(reelRepositoryProvider).getReelsStream();
});

final userReelsProvider = StreamProvider.family<List<ReelModel>, String>((ref, authorId) {
  return ref.watch(reelRepositoryProvider).getUserReelsStream(authorId);
});
