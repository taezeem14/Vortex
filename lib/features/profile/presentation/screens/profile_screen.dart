import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../app/theme/theme_provider.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/image_utils.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/verified_badge.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../chats/providers/chat_providers.dart';
import '../../../feed/models/post_model.dart';
import '../../../feed/presentation/widgets/post_card.dart';
import '../../../feed/providers/feed_providers.dart';
import '../../../home/presentation/screens/home_screen.dart';
import '../../../music/presentation/widgets/audio_lyrics_sheet.dart';
import '../../../music/services/audio_preview_manager.dart';
import '../../../notes/presentation/widgets/note_detail_sheet.dart';
import '../../../notes/providers/note_providers.dart';
import '../../../reels/providers/reel_providers.dart';
import '../../../status/presentation/widgets/status_ring.dart';
import '../../../status/providers/status_providers.dart';
import '../../models/user_model.dart';
import '../../providers/user_providers.dart';
import '../widgets/follow_list_sheet.dart';
import '../widgets/highlights_row.dart';
import 'admin_panel_screen.dart';
import 'edit_profile_screen.dart';
import 'settings_screen.dart';

/// Authentic Instagram Profile Screen:
/// Top bar (username ⌄, +, ☰), Avatar with Story Ring & Floating Profile Note,
/// clean horizontal Posts/Followers/Following counts, Bio + Profile Music (Sine),
/// Edit/Share or Follow/Message pills, Story Highlights row, and 3-column Posts/Reels/Saved grids!
class ProfileScreen extends ConsumerStatefulWidget {
  final String? userId;

  const ProfileScreen({super.key, this.userId});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final AudioPreviewManager _audio = AudioPreviewManager.instance;
  String? _activeSongCtxId;
  bool _isFollowActionInFlight = false;
  bool _isOpeningChat = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) setState(() {});
    });
    _audio.addListener(_onAudioChanged);
  }

  @override
  void dispose() {
    _audio.removeListener(_onAudioChanged);
    if (_activeSongCtxId != null && _audio.activeContextId == _activeSongCtxId) {
      unawaited(_audio.stop());
    }
    _tabController.dispose();
    super.dispose();
  }

  void _onAudioChanged() {
    if (mounted) setState(() {});
  }

  void _showMenuSheet(BuildContext context, UserModel user) {
    final isAdmin = user.username.toLowerCase() == 'taezeem' || user.isAdmin;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.secondaryBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderDivider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: Icon(PhosphorIcons.gear(), color: AppColors.primaryText),
              title: Text('Settings and activity', style: AppTextStyles.baseRegular),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
              },
            ),
            ListTile(
              leading: Icon(
                AppColors.isDark ? PhosphorIcons.sun() : PhosphorIcons.moon(),
                color: AppColors.primaryText,
              ),
              title: Text(AppColors.isDark ? 'Switch to Light mode' : 'Switch to Dark mode',
                  style: AppTextStyles.baseRegular),
              onTap: () {
                Navigator.pop(ctx);
                ref.read(themeModeProvider.notifier).toggleTheme();
              },
            ),
            if (isAdmin)
              ListTile(
                leading: const Icon(Icons.shield, color: AppColors.instagramBlue),
                title: Text('Admin Control Panel',
                    style: AppTextStyles.baseBold.copyWith(color: AppColors.instagramBlue)),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminPanelScreen()));
                },
              ),
            Divider(color: AppColors.borderDivider, height: 1),
            ListTile(
              leading: Icon(PhosphorIcons.signOut(), color: AppColors.destructive),
              title: Text('Log out', style: TextStyle(color: AppColors.destructive, fontWeight: FontWeight.w600)),
              onTap: () async {
                Navigator.pop(ctx);
                await ref.read(authRepositoryProvider).signOut();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _showPostModal(PostModel post) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.primaryBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        maxChildSize: 0.96,
        minChildSize: 0.5,
        expand: false,
        builder: (_, ctrl) => SingleChildScrollView(
          controller: ctrl,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderDivider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 8),
              PostCard(post: post),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = ref.watch(authStateProvider).value?.uid;
    final targetUid = widget.userId ?? currentUid;

    if (targetUid == null) {
      return Scaffold(
        backgroundColor: AppColors.primaryBackground,
        body: Center(child: CircularProgressIndicator(color: AppColors.mutedText)),
      );
    }

    final profileAsync = ref.watch(userProfileStreamProvider(targetUid));
    final postsAsync = ref.watch(userPostsProvider(targetUid));
    final reelsAsync = ref.watch(userReelsProvider(targetUid));
    final likedPostsAsync = ref.watch(likedPostsProvider(targetUid));
    final savedPostsAsync = (currentUid != null && targetUid == currentUid)
        ? ref.watch(userBookmarkedPostsProvider(currentUid))
        : const AsyncValue<List<PostModel>>.data([]);
    final userNote = ref.watch(userNoteProvider(targetUid)).value;

    return Scaffold(
      backgroundColor: AppColors.primaryBackground,
      body: profileAsync.when(
        data: (user) {
          if (user == null) {
            return Center(child: Text('User not found', style: AppTextStyles.smMuted));
          }
          final isMe = user.uid == currentUid;
          final posts = postsAsync.value ?? [];
          final reels = reelsAsync.value ?? [];
          final profileSong = user.toProfileSong();
          final songCtxId = 'profile_song_${user.uid}';

          return CustomScrollView(
            slivers: [
              // Authentic Instagram Profile AppBar
              SliverAppBar(
                pinned: true,
                backgroundColor: AppColors.primaryBackground,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                leading: widget.userId != null
                    ? IconButton(
                        icon: Icon(PhosphorIcons.caretLeft(), color: AppColors.primaryText),
                        onPressed: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/feed');
                          }
                        },
                      )
                    : null,
                title: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        user.username,
                        style: AppTextStyles.lgBold.copyWith(fontSize: 21),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    VerifiedBadge(
                      isVerified: user.isVerified,
                      username: user.username,
                      isAdminUser: user.isAdmin,
                      customBadgeText: user.customBadgeText,
                      customBadgeColor: user.customBadgeColor,
                      customBadgeIcon: user.customBadgeIcon,
                      size: 16,
                    ),
                    if (isMe) ...[
                      const SizedBox(width: 4),
                      Icon(PhosphorIcons.caretDown(PhosphorIconsStyle.bold),
                          size: 13, color: AppColors.primaryText),
                    ],
                  ],
                ),
                actions: [
                  if (isMe) ...[
                    IconButton(
                      icon: Icon(PhosphorIcons.plusSquare(), color: AppColors.primaryText, size: 25),
                      onPressed: () => HomeScreen.showInstagramCreateSheet(context),
                    ),
                    IconButton(
                      icon: Icon(PhosphorIcons.list(), color: AppColors.primaryText, size: 26),
                      onPressed: () => _showMenuSheet(context, user),
                    ),
                  ],
                ],
              ),

              // Profile Header + Bio + Profile Song + Action Buttons + Highlights
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Row(
                        children: [
                          // Avatar with Story Ring & Non-Overflowing Floating Note Bubble
                          Consumer(
                            builder: (context, ref, _) {
                              final statuses = ref.watch(userStatusesProvider(user.uid)).value ?? [];
                              final hasUnseen = statuses.any((s) => !s.viewers.contains(currentUid ?? ''));
                              final isCloseFriends = statuses.any((s) => s.isCloseFriends);
                              final showNote = userNote != null || isMe;
                              final clampedScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(0.85, 1.05);

                              return SizedBox(
                                width: 88,
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  alignment: Alignment.topCenter,
                                  children: [
                                    Padding(
                                      padding: EdgeInsets.only(top: showNote ? 22 : 0),
                                      child: GestureDetector(
                                        onTap: () {
                                          if (statuses.isNotEmpty) {
                                            context.push('/status/${user.uid}');
                                          } else if (isMe) {
                                            context.push('/create-status');
                                          }
                                        },
                                        child: StatusRing(
                                          hasStory: statuses.isNotEmpty,
                                          hasUnseen: hasUnseen,
                                          isCloseFriends: isCloseFriends,
                                          strokeWidth: 2.5,
                                          padding: 2.4,
                                          child: AppAvatar(imageUrl: user.photoURL, radius: 38),
                                        ),
                                      ),
                                    ),
                                    if (showNote)
                                      Positioned(
                                        top: 0,
                                        left: 0,
                                        right: 0,
                                        child: Center(
                                          child: GestureDetector(
                                            onTap: () {
                                              if (userNote != null) {
                                                NoteDetailSheet.show(
                                                  context,
                                                  note: userNote,
                                                  author: user,
                                                  isMe: isMe,
                                                );
                                              } else if (isMe) {
                                                context.push('/create-note');
                                              }
                                            },
                                            child: Container(
                                              constraints: const BoxConstraints(maxWidth: 88),
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                              decoration: BoxDecoration(
                                                color: AppColors.isDark ? const Color(0xFF262626) : Colors.white,
                                                borderRadius: BorderRadius.circular(12),
                                                border: Border.all(
                                                  color: AppColors.borderDivider,
                                                  width: 0.6,
                                                ),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: Colors.black.withValues(alpha: 0.20),
                                                    blurRadius: 6,
                                                    offset: const Offset(0, 2),
                                                  ),
                                                ],
                                              ),
                                              child: Text(
                                                userNote != null
                                                    ? (userNote.hasMusic
                                                        ? '🎵 ${userNote.songTitle}'
                                                        : userNote.text)
                                                    : 'Note...',
                                                textScaler: TextScaler.linear(clampedScale),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                  color: userNote != null
                                                      ? AppColors.primaryText
                                                      : AppColors.mutedText,
                                                  fontSize: 10.2,
                                                  fontWeight: FontWeight.w600,
                                                  height: 1.1,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                          const SizedBox(width: 18),
                          // Exact Instagram Horizontal Stats Columns (zero overflow!)
                          Expanded(
                            child: Row(
                              children: [
                                Expanded(child: _statItem('${posts.length}', 'posts', null)),
                                Expanded(
                                  child: _statItem(
                                    '${user.followers.length}',
                                    'followers',
                                    () => FollowListSheet.show(
                                      context,
                                      title: 'Followers',
                                      userIds: user.followers,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: _statItem(
                                    '${user.following.length}',
                                    'following',
                                    () => FollowListSheet.show(
                                      context,
                                      title: 'Following',
                                      userIds: user.following,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Display Name, Pronouns, Bio, Website
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  user.displayName,
                                  style: AppTextStyles.smBold.copyWith(fontSize: 14),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (user.pronouns != null && user.pronouns!.isNotEmpty) ...[
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    user.pronouns!,
                                    style: AppTextStyles.xsRegular,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (user.bio.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(user.bio, style: AppTextStyles.smRegular),
                          ],
                          if (user.website != null && user.website!.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Icon(
                                  PhosphorIcons.linkSimple(),
                                  size: 13,
                                  color: AppColors.isDark ? const Color(0xFFE0F1FF) : const Color(0xFF00376B),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    user.website!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.xsBold.copyWith(
                                      color: AppColors.isDark ? const Color(0xFFE0F1FF) : const Color(0xFF00376B),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),

                    // Instagram Profile Music Bar (Sine Powered!)
                    if (profileSong != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
                        child: GestureDetector(
                          onTap: () => AudioLyricsSheet.show(
                            context,
                            song: profileSong,
                            clipStartMs: user.profileSongClipStartMs,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: AppColors.secondaryBackground,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.borderDivider, width: 0.6),
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(5),
                                  child: profileSong.artworkUrl.isNotEmpty
                                      ? CachedNetworkImage(
                                          imageUrl: profileSong.artworkUrl,
                                          width: 30,
                                          height: 30,
                                          fit: BoxFit.cover,
                                        )
                                      : const Icon(Icons.music_note, size: 22),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: RichText(
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    text: TextSpan(
                                      children: [
                                        TextSpan(text: profileSong.title, style: AppTextStyles.xsBold),
                                        TextSpan(text: ' · ${profileSong.artist}', style: AppTextStyles.xsRegular),
                                      ],
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () {
                                    _activeSongCtxId = songCtxId;
                                    _audio.playSong(
                                      profileSong,
                                      contextId: songCtxId,
                                      clipStartMs: user.profileSongClipStartMs,
                                    );
                                  },
                                  child: _audio.isLoadingContext(songCtxId)
                                      ? SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 1.8,
                                            color: AppColors.primaryText,
                                          ),
                                        )
                                      : Icon(
                                          _audio.isPlayingContext(songCtxId)
                                              ? Icons.pause_rounded
                                              : Icons.play_arrow_rounded,
                                          color: AppColors.primaryText,
                                          size: 22,
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                    // Instagram Action Buttons Row (modeled on ProfileView.swift)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                      child: isMe
                          ? Row(
                              children: [
                                Expanded(
                                  child: _igActionButton(
                                    label: 'Edit profile',
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => EditProfileScreen(user: user)),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: _igActionButton(
                                    label: 'Share profile',
                                    onTap: () {
                                      Clipboard.setData(ClipboardData(text: '@${user.username} on Vortex'));
                                      context.showSnackBar('Profile link copied!');
                                    },
                                  ),
                                ),
                                const SizedBox(width: 6),
                                GestureDetector(
                                  onTap: () => context.go('/search'),
                                  child: Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: AppColors.elevatedSurface,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Icon(PhosphorIcons.userPlus(), size: 17, color: AppColors.primaryText),
                                  ),
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                if (currentUid != null) ...[
                                  Expanded(child: _buildFollowBtn(currentUid, user)),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: _igActionButton(
                                      label: _isOpeningChat ? 'Opening...' : 'Message',
                                      onTap: () async {
                                        if (_isOpeningChat) return;
                                        setState(() => _isOpeningChat = true);
                                        try {
                                          final chat = await ref
                                              .read(chatRepositoryProvider)
                                              .createDirectChat(currentUid, user.uid);
                                          if (context.mounted) context.push('/chat/${chat.chatId}');
                                        } catch (e) {
                                          if (context.mounted) {
                                            context.showSnackBar('Could not open chat: $e', isError: true);
                                          }
                                        } finally {
                                          if (mounted) setState(() => _isOpeningChat = false);
                                        }
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    onTap: () => context.go('/search'),
                                    child: Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: AppColors.elevatedSurface,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Icon(PhosphorIcons.userPlus(), size: 17, color: AppColors.primaryText),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                    ),

                    // Story Highlights Row
                    HighlightsRow(userId: user.uid, isMe: isMe),
                    const SizedBox(height: 4),
                  ],
                ),
              ),

              // Sticky Pinned Instagram 3-Icon Tab Bar (Posts Grid | Reels | Saved/Liked)
              SliverPersistentHeader(
                pinned: true,
                delegate: _ProfileTabBarDelegate(
                  backgroundColor: AppColors.primaryBackground,
                  borderColor: AppColors.borderDivider,
                  tabBar: TabBar(
                    controller: _tabController,
                    indicatorColor: AppColors.primaryText,
                    indicatorWeight: 1.5,
                    dividerColor: Colors.transparent,
                    labelColor: AppColors.primaryText,
                    unselectedLabelColor: AppColors.mutedText,
                    tabs: [
                      Tab(icon: Icon(PhosphorIcons.squaresFour(), size: 24)),
                      Tab(icon: Icon(PhosphorIcons.filmReel(), size: 24)),
                      Tab(
                        icon: Icon(
                          isMe ? PhosphorIcons.bookmarkSimple() : PhosphorIcons.heart(),
                          size: 24,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Tab 0: 3-Column Posts Grid
              if (_tabController.index == 0)
                posts.isEmpty
                    ? SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(PhosphorIcons.camera(), size: 46, color: AppColors.mutedText),
                              const SizedBox(height: 10),
                              Text('No Posts Yet', style: AppTextStyles.baseBold),
                            ],
                          ),
                        ),
                      )
                    : SliverGrid(
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 1.5,
                          mainAxisSpacing: 1.5,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, idx) => _postGridTile(posts[idx]),
                          childCount: posts.length,
                        ),
                      )
              // Tab 1: 3-Column 9:16 Reels Grid
              else if (_tabController.index == 1)
                reels.isEmpty
                    ? SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(PhosphorIcons.filmReel(), size: 46, color: AppColors.mutedText),
                              const SizedBox(height: 10),
                              Text('No Reels Yet', style: AppTextStyles.baseBold),
                            ],
                          ),
                        ),
                      )
                    : SliverGrid(
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 1.5,
                          mainAxisSpacing: 1.5,
                          childAspectRatio: 9 / 16,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, idx) {
                            final reel = reels[idx];
                            return GestureDetector(
                              onTap: () => context.go('/reels?reelId=${Uri.encodeComponent(reel.reelId)}'),
                              child: Container(
                                color: AppColors.secondaryBackground,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    if (reel.audioArtworkUrl != null && reel.audioArtworkUrl!.isNotEmpty)
                                      CachedNetworkImage(imageUrl: reel.audioArtworkUrl!, fit: BoxFit.cover)
                                    else
                                      Center(child: Icon(PhosphorIcons.filmReel(), color: AppColors.mutedText, size: 32)),
                                    Container(
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [Colors.transparent, Colors.black54],
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      left: 6,
                                      bottom: 6,
                                      child: Row(
                                        children: [
                                          const Icon(Icons.play_arrow_outlined, color: Colors.white, size: 15),
                                          Text(
                                            '${reel.likes.length}',
                                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                          childCount: reels.length,
                        ),
                      )
              // Tab 2: Saved (self) or Liked (others) 3-Column Grid
              else
                (isMe ? savedPostsAsync : likedPostsAsync).when(
                  data: (list) {
                    if (list.isEmpty) {
                      return SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Text(
                            isMe ? 'No saved posts' : 'No liked posts',
                            style: AppTextStyles.smMuted,
                          ),
                        ),
                      );
                    }
                    return SliverGrid(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 1.5,
                        mainAxisSpacing: 1.5,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, idx) => _postGridTile(list[idx]),
                        childCount: list.length,
                      ),
                    );
                  },
                  loading: () => SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.mutedText)),
                    ),
                  ),
                  error: (_, _) => const SliverToBoxAdapter(child: SizedBox.shrink()),
                ),
            ],
          );
        },
        loading: () => Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.mutedText)),
        error: (_, _) => Center(child: Text('Could not load profile', style: AppTextStyles.smMuted)),
      ),
    );
  }

  Widget _statItem(String count, String label, VoidCallback? onTap) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(count, style: AppTextStyles.mdBold.copyWith(fontSize: 16)),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.xsRegular.copyWith(color: AppColors.primaryText, fontSize: 12.5),
          ),
        ],
      ),
    );
  }

  Widget _igActionButton({required String label, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.elevatedSurface,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.smBold.copyWith(fontSize: 13.5),
        ),
      ),
    );
  }

  Widget _buildFollowBtn(String currentUid, UserModel targetUser) {
    final isFollowing = targetUser.followers.contains(currentUid);
    return GestureDetector(
      onTap: () async {
        if (_isFollowActionInFlight) return;
        setState(() => _isFollowActionInFlight = true);
        try {
          if (isFollowing) {
            await ref.read(userRepositoryProvider).unfollowUser(currentUid, targetUser.uid);
          } else {
            await ref.read(userRepositoryProvider).followUser(currentUid, targetUser.uid);
          }
        } catch (e) {
          if (mounted) {
            context.showSnackBar('Could not update follow status: $e', isError: true);
          }
        } finally {
          if (mounted) setState(() => _isFollowActionInFlight = false);
        }
      },
      child: Opacity(
        opacity: _isFollowActionInFlight ? 0.6 : 1.0,
        child: Container(
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isFollowing ? AppColors.elevatedSurface : AppColors.instagramBlue,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            isFollowing ? 'Following' : 'Follow',
            style: AppTextStyles.smBold.copyWith(
              fontSize: 13.5,
              color: isFollowing ? AppColors.primaryText : Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  Widget _postGridTile(PostModel post) {
    return GestureDetector(
      onTap: () => _showPostModal(post),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            color: AppColors.secondaryBackground,
            child: post.mediaURLs.isNotEmpty
                ? ImageUtils.buildUniversalImage(post.mediaURLs.first, fit: BoxFit.cover)
                : Center(child: Icon(Icons.article_outlined, color: AppColors.mutedText)),
          ),
          if (post.mediaURLs.length > 1)
            const Positioned(
              top: 6,
              right: 6,
              child: Icon(Icons.collections_rounded, color: Colors.white, size: 16),
            )
          else if (post.hasMusic)
            const Positioned(
              top: 6,
              right: 6,
              child: Icon(Icons.music_note_rounded, color: Colors.white, size: 16),
            ),
        ],
      ),
    );
  }
}

class _ProfileTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  final Color backgroundColor;
  final Color borderColor;

  _ProfileTabBarDelegate({
    required this.tabBar,
    required this.backgroundColor,
    required this.borderColor,
  });

  @override
  double get minExtent => 46;

  @override
  double get maxExtent => 46;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border(
          top: BorderSide(color: borderColor, width: 0.4),
          bottom: BorderSide(color: borderColor, width: 0.4),
        ),
      ),
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(covariant _ProfileTabBarDelegate oldDelegate) {
    return oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.tabBar != tabBar;
  }
}
