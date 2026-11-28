import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../chats/providers/chat_providers.dart';
import '../../../home/presentation/screens/home_screen.dart';
import '../../../notifications/providers/notification_providers.dart';
import '../../models/post_model.dart';
import '../../providers/feed_provider.dart';
import '../../providers/feed_providers.dart';
import '../../providers/feed_state.dart';
import '../widgets/post_card.dart';
import '../widgets/stories_row.dart';

/// Exact Instagram Home Feed Screen:
/// Script wordmark with dropdown ("For You" / "Following"), Create (+), Activity Heart (♡),
/// Stories tray with gradient rings, and edge-to-edge Feed cards.
class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  String _feedMode = 'For You'; // 'For You' or 'Following'
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_feedMode == 'For You' &&
        _scrollController.hasClients &&
        _scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 250) {
      ref.read(recommendedFeedStateProvider.notifier).loadMore();
    }
  }

  void _showFeedSwitcherMenu(BuildContext context) async {
    final RenderBox overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final selected = await showMenu<String>(
      context: context,
      color: AppColors.elevatedSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      position: RelativeRect.fromLTRB(16, 92, overlay.size.width - 180, 0),
      items: [
        PopupMenuItem(
          value: 'For You',
          child: Row(
            children: [
              Icon(PhosphorIcons.sparkle(), size: 18, color: AppColors.primaryText),
              const SizedBox(width: 10),
              Text('For You', style: AppTextStyles.baseBold),
              if (_feedMode == 'For You') ...[
                const Spacer(),
                Icon(Icons.check, size: 16, color: AppColors.instagramBlue),
              ],
            ],
          ),
        ),
        PopupMenuItem(
          value: 'Following',
          child: Row(
            children: [
              Icon(PhosphorIcons.users(), size: 18, color: AppColors.primaryText),
              const SizedBox(width: 10),
              Text('Following', style: AppTextStyles.baseBold),
              if (_feedMode == 'Following') ...[
                const Spacer(),
                Icon(Icons.check, size: 16, color: AppColors.instagramBlue),
              ],
            ],
          ),
        ),
      ],
    );
    if (selected != null && selected != _feedMode) {
      setState(() => _feedMode = selected);
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final unreadNotificationsCount = ref.watch(unreadNotificationsCountProvider);
    final currentUid = ref.watch(authStateProvider).value?.uid ?? '';
    final chatsAsync = ref.watch(userChatsProvider);
    int unreadDms = 0;
    if (currentUid.isNotEmpty) {
      for (final c in chatsAsync.value ?? []) {
        unreadDms += (c.unreadCount[currentUid] ?? 0) as int;
      }
    }

    return Scaffold(
      backgroundColor: AppColors.primaryBackground,
      body: RefreshIndicator(
        onRefresh: () async {
          if (_feedMode == 'For You') {
            await ref.read(recommendedFeedStateProvider.notifier).fetchInitial(force: true);
          } else {
            ref.invalidate(feedPostsProvider);
            ref.invalidate(followingFeedProvider);
            try {
              await ref.read(feedPostsProvider.future);
            } catch (_) {}
          }
        },
        color: AppColors.primaryText,
        backgroundColor: AppColors.elevatedSurface,
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // Authentic Instagram Floating SliverAppBar
            SliverAppBar(
              floating: true,
              snap: true,
              backgroundColor: AppColors.primaryBackground,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              titleSpacing: 16,
              title: GestureDetector(
                onTap: () => _showFeedSwitcherMenu(context),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _feedMode == 'For You' ? 'Vortex' : 'Following',
                      style: _feedMode == 'For You'
                          ? AppTextStyles.wordmark
                          : AppTextStyles.lgBold,
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      PhosphorIcons.caretDown(PhosphorIconsStyle.bold),
                      size: 14,
                      color: AppColors.primaryText,
                    ),
                  ],
                ),
              ),
              actions: [
                IconButton(
                  icon: Icon(PhosphorIcons.plusSquare(), color: AppColors.primaryText, size: 25),
                  onPressed: () => HomeScreen.showInstagramCreateSheet(context),
                  tooltip: 'Create',
                ),
                Stack(
                  children: [
                    IconButton(
                      icon: Icon(PhosphorIcons.heart(), color: AppColors.primaryText, size: 25),
                      onPressed: () => context.push('/notifications'),
                      tooltip: 'Notifications',
                    ),
                    if (unreadNotificationsCount > 0)
                      Positioned(
                        right: 10,
                        top: 10,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.instagramLikeRed,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
                Stack(
                  children: [
                    IconButton(
                      icon: Icon(PhosphorIcons.paperPlaneTilt(), color: AppColors.primaryText, size: 24),
                      onPressed: () => context.go('/chats'),
                      tooltip: 'Messages',
                    ),
                    if (unreadDms > 0)
                      Positioned(
                        right: 7,
                        top: 7,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: AppColors.instagramLikeRed,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            unreadDms > 9 ? '9+' : '$unreadDms',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 4),
              ],
            ),

            // Stories Tray
            SliverToBoxAdapter(
              child: StoriesRow(
                onCreateStoryTap: () => context.push('/create-status'),
                onStoryTap: (uid) => context.push('/status/$uid'),
              ),
            ),

            // Feed Content
            if (_feedMode == 'For You')
              ..._buildRecommendedSlivers()
            else
              ..._buildFollowingSlivers(),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildRecommendedSlivers() {
    final FeedState feedState = ref.watch(recommendedFeedStateProvider);
    if (feedState.posts.isEmpty && feedState.isLoading) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.mutedText),
          ),
        ),
      ];
    }

    if (feedState.posts.isEmpty) {
      return [_buildEmptyFeedSliver()];
    }

    return [
      SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) => PostCard(
            key: ValueKey(feedState.posts[index].postId),
            post: feedState.posts[index],
          ),
          childCount: feedState.posts.length,
        ),
      ),
      if (feedState.isLoading)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.mutedText),
            ),
          ),
        ),
      const SliverToBoxAdapter(child: SizedBox(height: 24)),
    ];
  }

  List<Widget> _buildFollowingSlivers() {
    final postsAsync = ref.watch(followingFeedProvider);
    return postsAsync.when(
      data: (List<PostModel> posts) {
        if (posts.isEmpty) return [_buildEmptyFeedSliver()];
        return [
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => PostCard(
                key: ValueKey(posts[index].postId),
                post: posts[index],
              ),
              childCount: posts.length,
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ];
      },
      loading: () => [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.mutedText),
          ),
        ),
      ],
      error: (_, _) => [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Could not load Following feed', style: AppTextStyles.smMuted),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => ref.invalidate(followingFeedProvider),
                  child: Text('Retry', style: TextStyle(color: AppColors.instagramBlue)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyFeedSliver() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(PhosphorIcons.camera(), size: 54, color: AppColors.mutedText),
            const SizedBox(height: 14),
            Text('Welcome to Vortex', style: AppTextStyles.mdBold),
            const SizedBox(height: 6),
            Text(
              'Follow accounts or share your first photo.',
              style: AppTextStyles.smMuted,
            ),
          ],
        ),
      ),
    );
  }
}
