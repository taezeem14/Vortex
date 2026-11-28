import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/chat_repository.dart';
import '../data/message_repository.dart';
import '../models/chat_model.dart';
import '../models/message_model.dart';

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository();
});

final messageRepositoryProvider = Provider<MessageRepository>((ref) {
  return MessageRepository();
});

final userChatsProvider = StreamProvider<List<ChatModel>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value([]);
  return ref.watch(chatRepositoryProvider).getChatsStream(user.uid);
});

final chatMessagesProvider = StreamProvider.family<List<MessageModel>, String>((ref, chatId) {
  return ref.watch(messageRepositoryProvider).getMessagesStream(chatId);
});

final chatTypingProvider = StreamProvider.family<Map<String, bool>, String>((ref, chatId) {
  return ref.watch(chatRepositoryProvider).getTypingStream(chatId);
});

final typingNotifierProvider = Provider<TypingNotifier>((ref) {
  return TypingNotifier(ref);
});

class TypingNotifier {
  final Ref _ref;
  Timer? _debounceTimer;
  Timer? _inactivityTimer;
  bool _isTyping = false;

  TypingNotifier(this._ref);

  void onUserTyping(String chatId) {
    final user = _ref.read(authStateProvider).value;
    if (user == null) return;

    if (_debounceTimer?.isActive ?? false) return;
    _debounceTimer = Timer(const Duration(milliseconds: 300), () async {
      if (!_isTyping) {
        _isTyping = true;
        await _ref.read(chatRepositoryProvider).setTypingState(chatId, user.uid, true);
      }

      _inactivityTimer?.cancel();
      _inactivityTimer = Timer(const Duration(seconds: 3), () async {
        _isTyping = false;
        await _ref.read(chatRepositoryProvider).setTypingState(chatId, user.uid, false);
      });
    });
  }

  void cancelTyping(String chatId) async {
    final user = _ref.read(authStateProvider).value;
    if (user == null) return;
    
    _debounceTimer?.cancel();
    _inactivityTimer?.cancel();
    _isTyping = false;
    await _ref.read(chatRepositoryProvider).setTypingState(chatId, user.uid, false);
  }
}
