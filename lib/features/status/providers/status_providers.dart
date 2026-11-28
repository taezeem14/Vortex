import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/status_repository.dart';
import '../models/status_model.dart';

final statusRepositoryProvider = Provider<StatusRepository>((ref) {
  return StatusRepository();
});

final userStatusesProvider = StreamProvider.family<List<StatusModel>, String>((ref, uid) {
  return ref.watch(statusRepositoryProvider).getUserStatusesStream(uid);
});

final allActiveStatusesProvider = StreamProvider<List<StatusModel>>((ref) {
  return ref.watch(statusRepositoryProvider).getAllActiveStatuses();
});
