import 'package:cloud_firestore/cloud_firestore.dart';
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

/// Exact Instagram Bottom Navigation Bar:
/// Home | Explore | Create (+) | Reels | Messages (with unread badge) | Profile
/// Wait: Instagram's classic 5-icon bar has Home, Search, Reels, Messages (or Create +), Profile!
/// We use Instagram's 2025-2026 5-tab bar: Home | Reels | Messages (DM + Notes) | Search | Profile
/// OR classic Home | Search | Create (+) | Reels | Profile with DM icon in Feed AppBar!
/// Let's use the exact classic Instagram 5-icon bar: Home | Explore | Reels | Messages | Profile
/// AND Create (+) in Feed/Profile AppBars so ALL 5 core destinations (including Messages + Notes) are 1 tap away!
class HomeScreen extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const HomeScreen({
    super.key,
    required this.navigationShell,
  });

  void _onBranchTap(int branchIndex) {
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

  void _autoMigrateUsername(String uid) {
    FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .update({'hasSetupUsername': true})
        .catchError((_) {});
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isWeb = context.isWeb;
    final currentUserDoc = ref.watch(currentUserDocProvider).value;
    final setupCompletedLocal = ref.watch(usernameSetupCompletedProvider);

    if (currentUserDoc != null && currentUserDoc.isBanned) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await ref.read(authRepositoryProvider).signOut();
        if (context.mounted) {
          context.go('/login');
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Your account has been suspended by an administrator.'),
              backgroundColor: Color(0xFFED4956),
            ),
          );
        }
      });
      return Scaffold(
        backgroundColor: AppColors.primaryBackground,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primaryAccent),
        ),
      );
    }

    if (currentUserDoc != null && !currentUserDoc.hasSetupUsername && !setupCompletedLocal) {
      final createdAt = currentUserDoc.createdAt;
      final isRecentlyCreated =
          createdAt != null && DateTime.now().difference(createdAt).inMinutes < 5;

      if (isRecentlyCreated) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          context.go('/choose-username');
        });
        return Scaffold(
          backgroundColor: AppColors.primaryBackground,
          body: Center(
            child: CircularProgressIndicator(color: AppColors.primaryAccent),
          ),
        );
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _autoMigrateUsername(currentUserDoc.uid);
        });
      }
    }

    return Scaffold(
      backgroundColor: AppColors.primaryBackground,
      body: Row(
        children: [
          if (isWeb) _buildWebSidebar(context),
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
                onTap: () => _onBranchTap(0),
              ),
              // 1: Explore / Search
              _navIconButton(
                selected: navigationShell.currentIndex == 1,
                icon: PhosphorIcons.magnifyingGlass(),
                activeIcon: PhosphorIcons.magnifyingGlass(PhosphorIconsStyle.bold),
                color: iconColor,
                onTap: () => _onBranchTap(1),
              ),
              // 2: Reels
              _navIconButton(
                selected: navigationShell.currentIndex == 2,
                icon: PhosphorIcons.filmReel(),
                activeIcon: PhosphorIcons.filmReel(PhosphorIconsStyle.fill),
                color: iconColor,
                onTap: () => _onBranchTap(2),
              ),
              // 3: Messages + Notes (Instagram Paper Plane / Messenger)
              GestureDetector(
                onTap: () => _onBranchTap(3),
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
                onTap: () => _onBranchTap(4),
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

  Widget _buildWebSidebar(BuildContext context) {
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
                _buildSidebarItem(context, PhosphorIcons.house(), PhosphorIcons.house(PhosphorIconsStyle.fill), 'Home', 0),
                _buildSidebarItem(context, PhosphorIcons.magnifyingGlass(), PhosphorIcons.magnifyingGlass(PhosphorIconsStyle.bold), 'Search', 1),
                _buildSidebarItem(context, PhosphorIcons.filmReel(), PhosphorIcons.filmReel(PhosphorIconsStyle.fill), 'Reels', 2),
                _buildSidebarItem(context, PhosphorIcons.paperPlaneTilt(), PhosphorIcons.paperPlaneTilt(PhosphorIconsStyle.fill), 'Messages', 3),
                _buildSidebarItem(context, PhosphorIcons.plusSquare(), PhosphorIcons.plusSquare(PhosphorIconsStyle.fill), 'Create', -1),
                _buildSidebarItem(context, PhosphorIcons.user(), PhosphorIcons.user(PhosphorIconsStyle.fill), 'Profile', 4),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebarItem(
    BuildContext context,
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
          _onBranchTap(index);
        }
      },
    );
  }
}
