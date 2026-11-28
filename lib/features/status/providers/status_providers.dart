import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/status_repository.dart';
import '../models/status_model.dart';

final statusRepositoryProvider = Provider<StatusRepository>((ref) {
  return StatusRepository();
});

final userStatusesProvider = StreamProvider.autoDispose.family<List<StatusModel>, String>((ref, uid) {
  final authUser = ref.watch(authStateProvider).value;
  if (authUser == null || uid.isEmpty) return Stream.value(const []);
  return ref.watch(statusRepositoryProvider).getUserStatusesStream(uid);
});

final allActiveStatusesProvider = StreamProvider.autoDispose<List<StatusModel>>((ref) {
  final authUser = ref.watch(authStateProvider).value;
  if (authUser == null) return Stream.value(const []);
  return ref.watch(statusRepositoryProvider).getAllActiveStatuses();
});
