import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/choose_username_screen.dart';
import '../../features/auth/providers/auth_providers.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/feed/presentation/screens/feed_screen.dart';
import '../../features/feed/presentation/screens/create_post_screen.dart';
import '../../features/chats/presentation/screens/chats_list_screen.dart';
import '../../features/chats/presentation/screens/chat_detail_screen.dart';
import '../../features/search/presentation/screens/search_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/notifications/presentation/screens/notifications_screen.dart';
import '../../features/notes/presentation/screens/create_note_screen.dart';
import '../../features/status/presentation/screens/status_view_screen.dart';
import '../../features/status/presentation/screens/create_status_screen.dart';
import '../../features/groups/presentation/screens/create_group_screen.dart';
import '../../features/groups/presentation/screens/group_chat_screen.dart';
import '../../features/groups/presentation/widgets/group_info_sheet.dart';
import '../../features/reels/presentation/screens/reels_feed_screen.dart';
import '../../features/reels/presentation/screens/upload_reel_screen.dart';
import '../../features/calls/presentation/screens/call_screen.dart';
import '../../features/calls/presentation/screens/incoming_call_screen.dart';
import '../../features/calls/models/call_model.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _feedNavigatorKey = GlobalKey<NavigatorState>();
final _searchNavigatorKey = GlobalKey<NavigatorState>();
final _reelsNavigatorKey = GlobalKey<NavigatorState>();
final _chatsNavigatorKey = GlobalKey<NavigatorState>();
final _profileNavigatorKey = GlobalKey<NavigatorState>();

class _AuthRefreshNotifier extends ChangeNotifier {
  void trigger() => notifyListeners();
}

final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _AuthRefreshNotifier();
  ref.listen(authStateProvider, (previous, next) {
    refreshNotifier.trigger();
  });

  final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: refreshNotifier,
    routes: [
      GoRoute(
        path: '/',
        redirect: (_, _) => '/splash',
      ),
      GoRoute(
        path: '/splash',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/choose-username',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ChooseUsernameScreen(),
      ),
      GoRoute(
        path: '/create-post',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const CreatePostScreen(),
      ),
      GoRoute(
        path: '/create-status',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const CreateStatusScreen(),
      ),
      GoRoute(
        path: '/create-note',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const CreateNoteScreen(),
      ),
      GoRoute(
        path: '/upload-reel',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const UploadReelScreen(),
      ),
      GoRoute(
        path: '/status/:userId',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final userId = state.pathParameters['userId']!;
          return StatusViewScreen(userId: userId);
        },
      ),
      GoRoute(
        path: '/create-group',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const CreateGroupScreen(),
      ),
      GoRoute(
        path: '/group-chat/:groupId',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final groupId = state.pathParameters['groupId']!;
          return GroupChatScreen(groupId: groupId);
        },
      ),
      GoRoute(
        path: '/group-info/:groupId',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final groupId = state.pathParameters['groupId']!;
          return GroupInfoSheet(groupId: groupId);
        },
      ),
      GoRoute(
        path: '/call/:callId',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final callId = state.pathParameters['callId']!;
          final isIncomingStr = state.uri.queryParameters['isIncoming'] ?? 'false';
          return CallScreen(callId: callId, isIncoming: isIncomingStr == 'true');
        },
      ),
      GoRoute(
        path: '/incoming-call',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final call = state.extra;
          if (call is! CallModel) {
            return const Scaffold(body: Center(child: Text('Invalid call')));
          }
          return IncomingCallScreen(call: call);
        },
      ),
      GoRoute(
        path: '/chat/:chatId',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final chatId = state.pathParameters['chatId']!;
          return ChatDetailScreen(chatId: chatId);
        },
      ),
      GoRoute(
        path: '/profile/:userId',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final userId = state.pathParameters['userId']!;
          return ProfileScreen(userId: userId);
        },
      ),
      GoRoute(
        path: '/notifications',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/home',
        redirect: (_, _) => '/feed',
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return HomeScreen(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            navigatorKey: _feedNavigatorKey,
            routes: [
              GoRoute(
                path: '/feed',
                builder: (context, state) => const FeedScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _searchNavigatorKey,
            routes: [
              GoRoute(
                path: '/search',
                builder: (context, state) => const SearchScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _reelsNavigatorKey,
            routes: [
              GoRoute(
                path: '/reels',
                builder: (context, state) {
                  final initialReelId = state.uri.queryParameters['reelId'];
                  return ReelsFeedScreen(initialReelId: initialReelId);
                },
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _chatsNavigatorKey,
            routes: [
              GoRoute(
                path: '/chats',
                builder: (context, state) => const ChatsListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _profileNavigatorKey,
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
    redirect: (context, state) {
      final authState = ref.read(authStateProvider);
      final loc = state.matchedLocation;

      if (authState.isLoading) {
        return loc == '/splash' ? null : '/splash';
      }

      final user = authState.value;
      final isLoggingIn = loc == '/login';
      final isSplash = loc == '/splash';

      if (user == null) {
        if (!isLoggingIn && !isSplash) {
          return '/login';
        }
      } else {
        if (isLoggingIn || isSplash || loc == '/') {
          return '/feed';
        }
      }

      return null;
    },
  );

  ref.onDispose(() {
    router.dispose();
    refreshNotifier.dispose();
  });

  return router;
});
