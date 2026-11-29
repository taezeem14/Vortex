import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../chats/providers/chat_providers.dart';
import '../../../notifications/providers/notification_providers.dart';
import '../../models/post_model.dart';
import '../../providers/feed_provider.dart';
import '../../providers/feed_providers.dart';
import '../../providers/feed_state.dart';
import '../widgets/post_card.dart';
import '../widgets/stories_row.dart';

/// Exact Instagram Home Feed Screen (modeled on official Instagram & bhavnishkumar/InstagramUI):
/// Top Bar: Script wordmark + dropdown ("For You" / "Following") on left,
/// Activity Heart (♡) + Messenger Paper-Plane on right.
/// Swipe left anywhere on the feed header/whitespace or tap Paper-Plane to open Direct Messages!
class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  String _feedMode = 'For You';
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
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      position: RelativeRect.fromLTRB(14, 88, overlay.size.width - 180, 0),
      items: [
        PopupMenuItem(
          value: 'Following',
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Following', style: AppTextStyles.smBold.copyWith(fontSize: 14.5)),
              const SizedBox(width: 18),
              Icon(PhosphorIcons.users(), size: 19, color: AppColors.primaryText),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'For You',
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('For You', style: AppTextStyles.smBold.copyWith(fontSize: 14.5)),
              const SizedBox(width: 18),
              Icon(PhosphorIcons.star(), size: 19, color: AppColors.primaryText),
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
            // Authentic Instagram Top SliverAppBar
            SliverAppBar(
              floating: true,
              snap: true,
              toolbarHeight: 50,
              backgroundColor: AppColors.primaryBackground,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              titleSpacing: 14,
              title: GestureDetector(
                onTap: () => _showFeedSwitcherMenu(context),
                behavior: HitTestBehavior.opaque,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        _feedMode == 'For You' ? 'Vortex' : 'Following',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _feedMode == 'For You'
                            ? AppTextStyles.wordmark.copyWith(fontSize: 32, height: 1.05)
                            : AppTextStyles.lgBold.copyWith(fontSize: 21),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Icon(
                        PhosphorIcons.caretDown(PhosphorIconsStyle.bold),
                        size: 13,
                        color: AppColors.primaryText,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                // 1. Notifications Heart (♡)
                GestureDetector(
                  onTap: () => context.push('/notifications'),
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Center(
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Icon(PhosphorIcons.heart(), color: AppColors.primaryText, size: 26),
                          if (unreadNotificationsCount > 0)
                            Positioned(
                              right: -1,
                              top: 0,
                              child: Container(
                                width: 8.5,
                                height: 8.5,
                                decoration: BoxDecoration(
                                  color: AppColors.instagramLikeRed,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: AppColors.primaryBackground, width: 1.4),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                // 2. Direct Messages Paper-Plane / Messenger
                GestureDetector(
                  onTap: () => context.go('/chats'),
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 14, 0),
                    child: Center(
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Icon(PhosphorIcons.paperPlaneTilt(), color: AppColors.primaryText, size: 25),
                          if (unreadDms > 0)
                            Positioned(
                              right: -6,
                              top: -5,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.2),
                                decoration: BoxDecoration(
                                  color: AppColors.instagramLikeRed,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: AppColors.primaryBackground, width: 1.2),
                                ),
                                child: Text(
                                  unreadDms > 9 ? '9+' : '$unreadDms',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    height: 1.1,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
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
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.mutedText),
            ),
          ),
        ),
      const SliverToBoxAdapter(child: SizedBox(height: 16)),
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
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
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
                  child: const Text('Retry', style: TextStyle(color: AppColors.instagramBlue)),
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
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(PhosphorIcons.camera(), size: 52, color: AppColors.mutedText),
              const SizedBox(height: 14),
              Text('Welcome to Vortex', style: AppTextStyles.mdBold),
              const SizedBox(height: 6),
              Text(
                'Follow accounts or share your first photo.',
                textAlign: TextAlign.center,
                style: AppTextStyles.smMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
