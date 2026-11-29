import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'theme/app_theme.dart';
import 'theme/theme_provider.dart';
import 'theme/app_colors.dart';
import 'theme/app_text_styles.dart';
import 'router/app_router.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/providers/auth_providers.dart';
import '../features/notifications/data/notification_service.dart';
import '../features/calls/data/call_repository.dart';
import '../features/chats/models/chat_model.dart';
import '../features/chats/providers/chat_providers.dart';
import '../features/music/services/audio_preview_manager.dart';
import '../features/auth/presentation/screens/banned_screen.dart';
import '../core/services/meme_bot_service.dart';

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
  String? _notificationsInitUid;
  AuthRepository? _authRepo;
  bool _hasSeededChats = false;
  final Map<String, DateTime?> _seenChatTimestamps = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _authRepo = ref.read(authRepositoryProvider);
    _updateOnlineStatus(true);
    _startHeartbeat();
  }

  @override
  void dispose() {
    _authRepo?.updateOnlineStatus(false);
    _stopHeartbeat();
    _incomingCallSubscription?.cancel();
    NotificationService.instance.dispose();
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
      AudioPreviewManager.instance.pause();
      _updateOnlineStatus(false);
      _stopHeartbeat();
    }
  }

  void _checkForIncomingCalls() async {
    final user = ref.read(authStateProvider).value;
    if (user == null) return;
    final userDoc = ref.read(currentUserDocProvider).value;
    if (userDoc?.isBanned == true) return;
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
      if (!mounted) return;
      final user = ref.read(authStateProvider).value;
      final isBanned = ref.read(currentUserDocProvider).value?.isBanned == true;
      if (user != null && !isBanned) {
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
      if (!mounted) return;
      try {
        (_authRepo ?? ref.read(authRepositoryProvider))?.updateOnlineStatus(isOnline);
      } catch (_) {}
    });
  }

  void _startIncomingCallListener(String uid) {
    if (_listeningUid == uid) return;
    _listeningUid = uid;
    _incomingCallSubscription?.cancel();
    final callRepo = CallRepository();
    _incomingCallSubscription = callRepo.getCallStream(uid).listen(
      (call) {
        if (call != null && call.callId != _lastHandledCallId) {
          _lastHandledCallId = call.callId;
          if (!mounted) return;
          ref.read(routerProvider).push('/incoming-call', extra: call);
        }
      },
      onError: (_) {},
    );
  }

  void _initNotificationsOnce(String uid) {
    if (_notificationsInitUid == uid) return;
    _notificationsInitUid = uid;
    NotificationService.instance.init(uid);
    unawaited(MemeBotService.checkAndUploadDailyMeme());
  }

  void _cleanupSessionListeners() {
    _incomingCallSubscription?.cancel();
    _incomingCallSubscription = null;
    _lastHandledCallId = null;
    _listeningUid = null;
    _notificationsInitUid = null;
    _hasSeededChats = false;
    _seenChatTimestamps.clear();
    NotificationService.instance.dispose();
  }

  void _showInAppNotification(ChatModel chat) async {
    final lastMsg = chat.lastMessage;
    if (lastMsg == null || !mounted) return;

    // Skip banner if the user is already viewing this conversation.
    try {
      final router = ref.read(routerProvider);
      final currentLoc = router.routerDelegate.currentConfiguration.uri.path;
      if (currentLoc == '/chat/${chat.chatId}' ||
          currentLoc == '/group-chat/${chat.chatId}') {
        return;
      }
    } catch (_) {}

    String senderName = 'New Message';
    try {
      final sender = await ref.read(authRepositoryProvider).getUserDoc(lastMsg.senderId);
      if (!mounted) return;
      senderName = sender?.displayName ?? 'New Message';
    } catch (_) {
      if (!mounted) return;
    }

    scaffoldMessengerKey.currentState?.hideCurrentSnackBar();
    scaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.elevatedSurface,
        margin: const EdgeInsets.all(12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Row(
          children: [
            Icon(
              PhosphorIcons.chatCircle(PhosphorIconsStyle.fill),
              color: AppColors.primaryAccent,
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    chat.type == 'group' ? 'New Group Message' : senderName,
                    style: AppTextStyles.smBold.copyWith(color: AppColors.primaryText),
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
            if (!mounted) return;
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

    // Always register listeners BEFORE any conditional early return so sign-out cleanup works.
    ref.listen(authStateProvider, (previous, next) {
      final user = next.value;
      if (user != null) {
        _initNotificationsOnce(user.uid);
        _startIncomingCallListener(user.uid);
      } else {
        AudioPreviewManager.instance.stop();
        _cleanupSessionListeners();
      }
    });

    ref.listen<AsyncValue<List<ChatModel>>>(userChatsProvider, (previous, next) {
      if (authState == null || isBanned) return;
      final newChats = next.value;
      if (newChats == null) return;

      if (!_hasSeededChats) {
        _hasSeededChats = true;
        for (final c in newChats) {
          _seenChatTimestamps[c.chatId] = c.lastMessage?.timestamp;
        }
        return;
      }

      for (final newChat in newChats) {
        final newMsg = newChat.lastMessage;
        final prevTs = _seenChatTimestamps[newChat.chatId];
        final isTracked = _seenChatTimestamps.containsKey(newChat.chatId);
        _seenChatTimestamps[newChat.chatId] = newMsg?.timestamp;

        if (newMsg == null || newMsg.senderId == authState.uid) continue;

        final isNew = !isTracked ||
            (newMsg.timestamp != null &&
                (prevTs == null || newMsg.timestamp!.isAfter(prevTs)));

        if (isNew) {
          _showInAppNotification(newChat);
        }
      }
    });

    if (isBanned) {
      _incomingCallSubscription?.cancel();
      _incomingCallSubscription = null;
      _listeningUid = null;
      _stopHeartbeat();
      AudioPreviewManager.instance.stop();

      return MaterialApp(
        title: 'Vortex',
        debugShowCheckedModeBanner: false,
        themeMode: themeMode,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const BannedScreen(),
      );
    }

    if (authState != null &&
        (_listeningUid != authState.uid || _notificationsInitUid != authState.uid)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _startIncomingCallListener(authState.uid);
          _initNotificationsOnce(authState.uid);
        }
      });
    }

    return MaterialApp.router(
      title: 'Vortex',
      scaffoldMessengerKey: scaffoldMessengerKey,
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      routerConfig: router,
      builder: (context, child) => KeyedSubtree(
        key: ValueKey<ThemeMode>(themeMode),
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}
