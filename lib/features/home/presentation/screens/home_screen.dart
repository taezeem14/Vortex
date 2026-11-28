import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/image_utils.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../chats/providers/chat_providers.dart';
import '../../../music/services/audio_preview_manager.dart';

class ActiveTabIndexNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void setIndex(int index) {
    if (state != index) state = index;
  }
}

final activeTabIndexProvider = NotifierProvider<ActiveTabIndexNotifier, int>(
  ActiveTabIndexNotifier.new,
);

/// Exact Instagram 5-tab Bottom Navigation Bar:
/// Home | Explore | Reels | Messages (with unread badge) | Profile
class HomeScreen extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const HomeScreen({
    super.key,
    required this.navigationShell,
  });

  void _onBranchTap(WidgetRef ref, int branchIndex) {
    if (branchIndex != navigationShell.currentIndex) {
      AudioPreviewManager.instance.stop();
    }
    ref.read(activeTabIndexProvider.notifier).setIndex(branchIndex);
    navigationShell.goBranch(
      branchIndex,
      initialLocation: branchIndex == navigationShell.currentIndex,
    );
  }

  static void showInstagramCreateSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.secondaryBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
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
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text('Create', style: AppTextStyles.mdBold),
              ),
              Divider(color: AppColors.borderDivider, height: 0.5),
              _createTile(
                context,
                icon: PhosphorIcons.squaresFour(),
                title: 'Post',
                subtitle: 'Share photos & music to your feed',
                onTap: () {
                  Navigator.pop(context);
                  context.push('/create-post');
                },
              ),
              _createTile(
                context,
                icon: PhosphorIcons.filmReel(),
                title: 'Reel',
                subtitle: 'Upload a short video with audio',
                onTap: () {
                  Navigator.pop(context);
                  context.push('/upload-reel');
                },
              ),
              _createTile(
                context,
                icon: PhosphorIcons.plusCircle(),
                title: 'Story',
                subtitle: '24h photo, text & synced lyrics music story',
                onTap: () {
                  Navigator.pop(context);
                  context.push('/create-status');
                },
              ),
              _createTile(
                context,
                icon: PhosphorIcons.musicNotesSimple(),
                title: 'Note',
                subtitle: 'Share a 24h thought with a song & lyrics',
                onTap: () {
                  Navigator.pop(context);
                  context.push('/create-note');
                },
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  static Widget _createTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: AppColors.primaryText, size: 24),
      title: Text(title, style: AppTextStyles.baseBold),
      subtitle: Text(subtitle, style: AppTextStyles.xsRegular),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isWeb = context.isWeb;
    final currentUserDoc = ref.watch(currentUserDocProvider).value;
    final setupCompletedLocal = ref.watch(usernameSetupCompletedProvider);

    // Keep activeTabIndexProvider synchronized with GoRouter branch switches (e.g., context.go('/chats')).
    if (ref.read(activeTabIndexProvider) != navigationShell.currentIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(activeTabIndexProvider.notifier).setIndex(navigationShell.currentIndex);
      });
    }

    if (currentUserDoc != null && !currentUserDoc.hasSetupUsername && !setupCompletedLocal) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          context.go('/choose-username');
        }
      });
      return Scaffold(
        backgroundColor: AppColors.primaryBackground,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primaryAccent),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.primaryBackground,
      body: Row(
        children: [
          if (isWeb) _buildWebSidebar(context, ref),
          Expanded(
            child: Center(
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: isWeb ? 935 : double.infinity,
                ),
                child: navigationShell,
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: !isWeb ? _buildInstagramBottomBar(context, ref) : null,
    );
  }

  Widget _buildInstagramBottomBar(BuildContext context, WidgetRef ref) {
    final currentUserDoc = ref.watch(currentUserDocProvider).value;
    final currentUid = currentUserDoc?.uid ?? '';
    final chatsAsync = ref.watch(userChatsProvider);
    int unreadDmCount = 0;
    if (currentUid.isNotEmpty) {
      for (final chat in chatsAsync.value ?? []) {
        unreadDmCount += (chat.unreadCount[currentUid] ?? 0) as int;
      }
    }

    // Exact Instagram dark/light bottom bar (pure black on Reels tab!)
    final isReelsTab = navigationShell.currentIndex == 2;
    final barBg = isReelsTab ? Colors.black : AppColors.primaryBackground;
    final iconColor = isReelsTab ? Colors.white : AppColors.primaryText;

    return Container(
      decoration: BoxDecoration(
        color: barBg,
        border: Border(
          top: BorderSide(
            color: isReelsTab ? Colors.white12 : AppColors.borderDivider,
            width: 0.5,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 52,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              // 0: Home Feed
              _navIconButton(
                selected: navigationShell.currentIndex == 0,
                icon: PhosphorIcons.house(),
                activeIcon: PhosphorIcons.house(PhosphorIconsStyle.fill),
                color: iconColor,
                onTap: () => _onBranchTap(ref, 0),
              ),
              // 1: Explore / Search
              _navIconButton(
                selected: navigationShell.currentIndex == 1,
                icon: PhosphorIcons.magnifyingGlass(),
                activeIcon: PhosphorIcons.magnifyingGlass(PhosphorIconsStyle.bold),
                color: iconColor,
                onTap: () => _onBranchTap(ref, 1),
              ),
              // 2: Reels
              _navIconButton(
                selected: navigationShell.currentIndex == 2,
                icon: PhosphorIcons.filmReel(),
                activeIcon: PhosphorIcons.filmReel(PhosphorIconsStyle.fill),
                color: iconColor,
                onTap: () => _onBranchTap(ref, 2),
              ),
              // 3: Messages + Notes (Instagram Paper Plane / Messenger)
              GestureDetector(
                onTap: () => _onBranchTap(ref, 3),
                behavior: HitTestBehavior.opaque,
                child: SizedBox(
                  width: 56,
                  height: 52,
                  child: Center(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Icon(
                          navigationShell.currentIndex == 3
                              ? PhosphorIcons.paperPlaneTilt(PhosphorIconsStyle.fill)
                              : PhosphorIcons.paperPlaneTilt(),
                          color: iconColor,
                          size: 26,
                        ),
                        if (unreadDmCount > 0)
                          Positioned(
                            right: -6,
                            top: -4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: AppColors.instagramLikeRed,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                unreadDmCount > 9 ? '9+' : '$unreadDmCount',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              // 4: Profile Avatar
              GestureDetector(
                onTap: () => _onBranchTap(ref, 4),
                behavior: HitTestBehavior.opaque,
                child: SizedBox(
                  width: 56,
                  height: 52,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.all(1.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: navigationShell.currentIndex == 4
                              ? iconColor
                              : Colors.transparent,
                          width: 1.6,
                        ),
                      ),
                      child: currentUserDoc != null && currentUserDoc.photoURL.isNotEmpty
                          ? CircleAvatar(
                              radius: 13,
                              backgroundImage:
                                  ImageUtils.getUniversalImageProvider(currentUserDoc.photoURL),
                              onBackgroundImageError: (_, _) {},
                            )
                          : Icon(
                              navigationShell.currentIndex == 4
                                  ? PhosphorIcons.userCircle(PhosphorIconsStyle.fill)
                                  : PhosphorIcons.userCircle(),
                              color: iconColor,
                              size: 26,
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navIconButton({
    required bool selected,
    required IconData icon,
    required IconData activeIcon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 56,
        height: 52,
        child: Center(
          child: Icon(
            selected ? activeIcon : icon,
            color: color,
            size: 26,
          ),
        ),
      ),
    );
  }

  Widget _buildWebSidebar(BuildContext context, WidgetRef ref) {
    return Container(
      width: 240,
      decoration: BoxDecoration(
        color: AppColors.primaryBackground,
        border: Border(
          right: BorderSide(color: AppColors.borderDivider, width: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 28.0),
            child: Text('Vortex', style: AppTextStyles.wordmark),
          ),
          Expanded(
            child: Column(
              children: [
                _buildSidebarItem(context, ref, PhosphorIcons.house(), PhosphorIcons.house(PhosphorIconsStyle.fill), 'Home', 0),
                _buildSidebarItem(context, ref, PhosphorIcons.magnifyingGlass(), PhosphorIcons.magnifyingGlass(PhosphorIconsStyle.bold), 'Search', 1),
                _buildSidebarItem(context, ref, PhosphorIcons.filmReel(), PhosphorIcons.filmReel(PhosphorIconsStyle.fill), 'Reels', 2),
                _buildSidebarItem(context, ref, PhosphorIcons.paperPlaneTilt(), PhosphorIcons.paperPlaneTilt(PhosphorIconsStyle.fill), 'Messages', 3),
                _buildSidebarItem(context, ref, PhosphorIcons.plusSquare(), PhosphorIcons.plusSquare(PhosphorIconsStyle.fill), 'Create', -1),
                _buildSidebarItem(context, ref, PhosphorIcons.user(), PhosphorIcons.user(PhosphorIconsStyle.fill), 'Profile', 4),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebarItem(
    BuildContext context,
    WidgetRef ref,
    IconData icon,
    IconData activeIcon,
    String label,
    int index,
  ) {
    final isSelected = index == -1 ? false : navigationShell.currentIndex == index;
    return ListTile(
      leading: Icon(isSelected ? activeIcon : icon, color: AppColors.primaryText),
      title: Text(
        label,
        style: isSelected ? AppTextStyles.baseBold : AppTextStyles.baseRegular,
      ),
      onTap: () {
        if (index == -1) {
          showInstagramCreateSheet(context);
        } else {
          _onBranchTap(ref, index);
        }
      },
    );
  }
}
