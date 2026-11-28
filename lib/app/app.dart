import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'theme/app_theme.dart';
import 'theme/theme_provider.dart';
import 'theme/app_colors.dart';
import 'theme/app_text_styles.dart';
import 'router/app_router.dart';
import '../features/auth/providers/auth_providers.dart';
import '../features/notifications/data/notification_service.dart';
import '../features/calls/data/call_repository.dart';
import '../features/chats/models/chat_model.dart';
import '../features/chats/providers/chat_providers.dart';
import '../features/auth/presentation/screens/banned_screen.dart';

final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

class AntigravityApp extends ConsumerStatefulWidget {
  const AntigravityApp({super.key});

  @override
  ConsumerState<AntigravityApp> createState() => _AntigravityAppState();
}

class _AntigravityAppState extends ConsumerState<AntigravityApp> with WidgetsBindingObserver {
  StreamSubscription? _incomingCallSubscription;
  String? _lastHandledCallId;
  Timer? _heartbeatTimer;
  String? _listeningUid;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _updateOnlineStatus(true);
    _startHeartbeat();
  }

  @override
  void dispose() {
    _updateOnlineStatus(false);
    _stopHeartbeat();
    _incomingCallSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _updateOnlineStatus(true);
      _startHeartbeat();
      _checkForIncomingCalls();
    } else {
      _updateOnlineStatus(false);
      _stopHeartbeat();
    }
  }

  void _checkForIncomingCalls() async {
    final user = ref.read(authStateProvider).value;
    if (user == null) return;
    try {
      final activeCall = await CallRepository().getActiveIncomingCall(user.uid);
      if (activeCall != null && activeCall.callId != _lastHandledCallId) {
        _lastHandledCallId = activeCall.callId;
        if (mounted) {
          ref.read(routerProvider).push('/incoming-call', extra: activeCall);
        }
      }
    } catch (_) {}
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 60), (timer) {
      if (ref.read(authStateProvider).value != null) {
        _updateOnlineStatus(true);
      }
    });
  }

  void _stopHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  void _updateOnlineStatus(bool isOnline) {
    Future.microtask(() {
      try {
        ref.read(authRepositoryProvider).updateOnlineStatus(isOnline);
      } catch (_) {}
    });
  }

  void _startIncomingCallListener(String uid) {
    if (_listeningUid == uid) return;
    _listeningUid = uid;
    _incomingCallSubscription?.cancel();
    final callRepo = CallRepository();
    _incomingCallSubscription = callRepo.getCallStream(uid).listen((call) {
      if (call != null && call.callId != _lastHandledCallId) {
        _lastHandledCallId = call.callId;
        if (!mounted) return;
        final router = ref.read(routerProvider);
        router.push('/incoming-call', extra: call);
      }
    });
  }

  void _showInAppNotification(ChatModel chat) async {
    final lastMsg = chat.lastMessage;
    if (lastMsg == null) return;

    final senderUid = lastMsg.senderId;
    final sender = await ref.read(authRepositoryProvider).getUserDoc(senderUid);
    final senderName = sender?.displayName ?? 'New Message';

    scaffoldMessengerKey.currentState?.hideCurrentSnackBar();
    scaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.elevatedSurface,
        margin: const EdgeInsets.all(12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Row(
          children: [
            Icon(PhosphorIcons.chatCircle(PhosphorIconsStyle.fill), color: AppColors.primaryAccent, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    chat.type == 'group' ? 'New Group Message' : senderName,
                    style: AppTextStyles.smBold.copyWith(color: Colors.white),
                  ),
                  Text(
                    chat.type == 'group' ? '$senderName: ${lastMsg.text}' : lastMsg.text,
                    style: AppTextStyles.xsRegular.copyWith(color: AppColors.mutedText),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        action: SnackBarAction(
          label: 'Reply',
          textColor: AppColors.primaryAccent,
          onPressed: () {
            if (chat.type == 'group') {
              ref.read(routerProvider).push('/group-chat/${chat.chatId}');
            } else {
              ref.read(routerProvider).push('/chat/${chat.chatId}');
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);
    final authState = ref.watch(authStateProvider).value;
    final currentUserDoc = ref.watch(currentUserDocProvider).value;
    final isBanned = currentUserDoc != null && currentUserDoc.isBanned;

    if (isBanned) {
      return MaterialApp(
        title: 'Vortex',
        debugShowCheckedModeBanner: false,
        themeMode: themeMode,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const BannedScreen(),
      );
    }

    if (authState != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _startIncomingCallListener(authState.uid);
          NotificationService().init(authState.uid);
        }
      });
    }

    ref.listen(authStateProvider, (previous, next) {
      final user = next.value;
      if (user != null) {
        NotificationService().init(user.uid);
        _startIncomingCallListener(user.uid);
      } else {
        _incomingCallSubscription?.cancel();
        _incomingCallSubscription = null;
        _lastHandledCallId = null;
        _listeningUid = null;
      }
    });

    ref.listen<AsyncValue<List<ChatModel>>>(userChatsProvider, (previous, next) {
      final oldChats = previous?.value ?? [];
      final newChats = next.value ?? [];
      
      if (oldChats.isEmpty || authState == null) return;

      for (var newChat in newChats) {
        final oldChat = oldChats.firstWhere(
          (c) => c.chatId == newChat.chatId,
          orElse: () => newChat,
        );

        final newMsg = newChat.lastMessage;
        if (newMsg == null || newMsg.senderId == authState.uid) continue;

        final isNew = oldChat.lastMessage == null ||
            (newMsg.timestamp != null && (oldChat.lastMessage!.timestamp == null || newMsg.timestamp!.isAfter(oldChat.lastMessage!.timestamp!)));

        if (isNew) {
          _showInAppNotification(newChat);
        }
      }
    });

    return MaterialApp.router(
      title: 'Vortex',
      scaffoldMessengerKey: scaffoldMessengerKey,
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      routerConfig: router,
    );
  }
}
