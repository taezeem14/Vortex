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
import '../../../notifications/providers/notification_providers.dart';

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

/// Authentic Instagram 5-Tab Navigation Shell (modeled on official Instagram & bhavnishkumar/InstagramUI):
/// Bottom Bar: Home (0) | Search/Explore (1) | Create + (Modal) | Reels (branch 2) | Profile (branch 4)
/// Direct Messages (branch 3) opens from the top-right Messenger icon on Feed or Web sidebar!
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderDivider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Text('Create', style: AppTextStyles.baseBold.copyWith(fontSize: 16)),
              ),
              Divider(color: AppColors.borderDivider, height: 0.5),
              _createTile(
                sheetCtx,
                icon: PhosphorIcons.filmReel(),
                title: 'Reel',
                onTap: () {
                  Navigator.pop(sheetCtx);
                  context.push('/upload-reel');
                },
              ),
              Divider(color: AppColors.borderDivider, height: 0.5, indent: 56),
              _createTile(
                sheetCtx,
                icon: PhosphorIcons.squaresFour(),
                title: 'Post',
                onTap: () {
                  Navigator.pop(sheetCtx);
                  context.push('/create-post');
                },
              ),
              Divider(color: AppColors.borderDivider, height: 0.5, indent: 56),
              _createTile(
                sheetCtx,
                icon: PhosphorIcons.plusCircle(),
                title: 'Story',
                onTap: () {
                  Navigator.pop(sheetCtx);
                  context.push('/create-status');
                },
              ),
              Divider(color: AppColors.borderDivider, height: 0.5, indent: 56),
              _createTile(
                sheetCtx,
                icon: PhosphorIcons.musicNotesSimple(),
                title: 'Note',
                onTap: () {
                  Navigator.pop(sheetCtx);
                  context.push('/create-note');
                },
              ),
              const SizedBox(height: 10),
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
    required VoidCallback onTap,
  }) {
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
      leading: Icon(icon, color: AppColors.primaryText, size: 24),
      title: Text(title, style: AppTextStyles.baseRegular),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isWeb = context.isWeb;
    final currentUserDoc = ref.watch(currentUserDocProvider).value;
    final setupCompletedLocal = ref.watch(usernameSetupCompletedProvider);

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

    // Hide bottom bar when viewing Direct Messages inbox on mobile (exact Instagram behavior!)
    final isDmInboxBranch = navigationShell.currentIndex == 3;

    return Scaffold(
      backgroundColor: AppColors.primaryBackground,
      body: Row(
        children: [
          if (isWeb) _buildWebSidebar(context, ref),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isWeb ? 935 : double.infinity,
                ),
                child: navigationShell,
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: (!isWeb && !isDmInboxBranch)
          ? _buildInstagramBottomBar(context, ref)
          : null,
    );
  }

  Widget _buildInstagramBottomBar(BuildContext context, WidgetRef ref) {
    final currentUserDoc = ref.watch(currentUserDocProvider).value;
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
          height: 49,
          child: Row(
            children: [
              // 1. Home
              Expanded(
                child: _navIconButton(
                  selected: navigationShell.currentIndex == 0,
                  icon: PhosphorIcons.house(),
                  activeIcon: PhosphorIcons.house(PhosphorIconsStyle.fill),
                  color: iconColor,
                  onTap: () => _onBranchTap(ref, 0),
                ),
              ),
              // 2. Search / Explore
              Expanded(
                child: _navIconButton(
                  selected: navigationShell.currentIndex == 1,
                  icon: PhosphorIcons.magnifyingGlass(),
                  activeIcon: PhosphorIcons.magnifyingGlass(PhosphorIconsStyle.bold),
                  color: iconColor,
                  onTap: () => _onBranchTap(ref, 1),
                ),
              ),
              // 3. Create (+) — Center Instagram Tab
              Expanded(
                child: _navIconButton(
                  selected: false,
                  icon: PhosphorIcons.plusSquare(),
                  activeIcon: PhosphorIcons.plusSquare(PhosphorIconsStyle.fill),
                  color: iconColor,
                  onTap: () => showInstagramCreateSheet(context),
                ),
              ),
              // 4. Reels
              Expanded(
                child: _navIconButton(
                  selected: navigationShell.currentIndex == 2,
                  icon: PhosphorIcons.filmReel(),
                  activeIcon: PhosphorIcons.filmReel(PhosphorIconsStyle.fill),
                  color: iconColor,
                  onTap: () => _onBranchTap(ref, 2),
                ),
              ),
              // 5. Profile Avatar
              Expanded(
                child: GestureDetector(
                  onTap: () => _onBranchTap(ref, 4),
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(
                    height: 49,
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
                                radius: 12.5,
                                backgroundColor: AppColors.elevatedSurface,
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
        height: 49,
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
    final currentUid = ref.watch(authStateProvider).value?.uid ?? '';
    final chatsAsync = ref.watch(userChatsProvider);
    final unreadNotifs = ref.watch(unreadNotificationsCountProvider);
    int unreadDms = 0;
    if (currentUid.isNotEmpty) {
      for (final c in chatsAsync.value ?? []) {
        unreadDms += (c.unreadCount[currentUid] ?? 0) as int;
      }
    }

    return Container(
      width: 244,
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
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
            child: Text('Vortex', style: AppTextStyles.wordmark),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                _buildSidebarItem(context, ref, PhosphorIcons.house(), PhosphorIcons.house(PhosphorIconsStyle.fill), 'Home', 0),
                _buildSidebarItem(context, ref, PhosphorIcons.magnifyingGlass(), PhosphorIcons.magnifyingGlass(PhosphorIconsStyle.bold), 'Search', 1),
                _buildSidebarItem(context, ref, PhosphorIcons.filmReel(), PhosphorIcons.filmReel(PhosphorIconsStyle.fill), 'Reels', 2),
                _buildSidebarItem(context, ref, PhosphorIcons.paperPlaneTilt(), PhosphorIcons.paperPlaneTilt(PhosphorIconsStyle.fill), 'Messages', 3, badgeCount: unreadDms),
                _buildSidebarItem(context, ref, PhosphorIcons.heart(), PhosphorIcons.heart(PhosphorIconsStyle.fill), 'Notifications', -2, badgeCount: unreadNotifs),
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
    int index, {
    int badgeCount = 0,
  }) {
    final isSelected = index >= 0 && navigationShell.currentIndex == index;
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      leading: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(isSelected ? activeIcon : icon, color: AppColors.primaryText, size: 25),
          if (badgeCount > 0)
            Positioned(
              right: -5,
              top: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.instagramLikeRed,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  badgeCount > 9 ? '9+' : '$badgeCount',
                  style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w700),
                ),
              ),
            ),
        ],
      ),
      title: Text(
        label,
        style: isSelected ? AppTextStyles.baseBold : AppTextStyles.baseRegular,
      ),
      onTap: () {
        if (index == -1) {
          showInstagramCreateSheet(context);
        } else if (index == -2) {
          context.push('/notifications');
        } else {
          _onBranchTap(ref, index);
        }
      },
    );
  }
}
