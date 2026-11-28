import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/group_repository.dart';
import '../models/group_model.dart';

final groupRepositoryProvider = Provider<GroupRepository>((ref) {
  return GroupRepository();
});

final groupDetailsProvider = StreamProvider.family<GroupModel?, String>((ref, groupId) {
  return ref.watch(groupRepositoryProvider).getGroupStream(groupId);
});
