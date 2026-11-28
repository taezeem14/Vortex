import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/group_repository.dart';
import '../models/group_model.dart';

final groupRepositoryProvider = Provider<GroupRepository>((ref) {
  return GroupRepository();
});

final groupDetailsProvider = StreamProvider.autoDispose.family<GroupModel?, String>((ref, groupId) {
  final authUser = ref.watch(authStateProvider).value;
  if (authUser == null || groupId.isEmpty) return Stream.value(null);
  return ref.watch(groupRepositoryProvider).getGroupStream(groupId);
});
