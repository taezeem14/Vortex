import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/firestore_collections.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/user_repository.dart';
import '../models/user_model.dart';

final userRepositoryProvider = Provider<UserRepository>((ref) {
  return UserRepository();
});

final userProfileStreamProvider = StreamProvider.autoDispose.family<UserModel?, String>((ref, uid) {
  final authUser = ref.watch(authStateProvider).value;
  if (authUser == null || uid.isEmpty) return Stream.value(null);
  return ref.watch(userRepositoryProvider).getUserStream(uid);
});

final allUsersProvider = StreamProvider.autoDispose<List<UserModel>>((ref) {
  final authUser = ref.watch(authStateProvider).value;
  if (authUser == null) return Stream.value(const []);
  return FirebaseFirestore.instance
      .collection(FirestoreCollections.users)
      .snapshots()
      .map((snap) {
    final users = <UserModel>[];
    for (final doc in snap.docs) {
      try {
        users.add(UserModel.fromJson(doc.data()));
      } catch (_) {}
    }
    return users;
  });
});
