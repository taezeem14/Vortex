import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/auth_repository.dart';
import '../../profile/models/user_model.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository();
});

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
});

final currentUserDocProvider = StreamProvider<UserModel?>((ref) {
  final authState = ref.watch(authStateProvider).value;
  if (authState == null) {
    return Stream.value(null);
  }
  return ref.watch(authRepositoryProvider).getUserStream(authState.uid);
});

class UsernameSetupCompletedNotifier extends Notifier<bool> {
  @override
  bool build() {
    // Automatically reset whenever the signed-in user changes or signs out.
    ref.watch(authStateProvider.select((s) => s.value?.uid));
    return false;
  }

  void setCompleted(bool value) {
    state = value;
  }
}

final usernameSetupCompletedProvider = NotifierProvider<UsernameSetupCompletedNotifier, bool>(
  UsernameSetupCompletedNotifier.new,
);
