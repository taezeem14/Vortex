import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/verified_badge.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../providers/user_providers.dart';

/// Authentic Instagram Followers / Following Modal Sheet with Follow/Following buttons.
class FollowListSheet extends ConsumerStatefulWidget {
  final String title;
  final List<String> userIds;

  const FollowListSheet({
    super.key,
    required this.title,
    required this.userIds,
  });

  static void show(BuildContext context, {required String title, required List<String> userIds}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.secondaryBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => FollowListSheet(title: title, userIds: userIds),
    );
  }

  @override
  ConsumerState<FollowListSheet> createState() => _FollowListSheetState();
}

class _FollowListSheetState extends ConsumerState<FollowListSheet> {
  final Set<String> _inFlightUids = {};

  Future<void> _toggleFollow(String currentUid, String targetUid, bool isFollowing) async {
    if (_inFlightUids.contains(targetUid)) return;
    setState(() => _inFlightUids.add(targetUid));
    try {
      if (isFollowing) {
        await ref.read(userRepositoryProvider).unfollowUser(currentUid, targetUid);
      } else {
        await ref.read(userRepositoryProvider).followUser(currentUid, targetUid);
      }
    } catch (e) {
      if (mounted) {
        context.showSnackBar('Could not update follow status: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _inFlightUids.remove(targetUid));
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(currentUserDocProvider).value;

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      expand: false,
      builder: (_, scrollCtrl) {
        return Column(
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
              child: Text(widget.title, style: AppTextStyles.mdBold),
            ),
            Divider(color: AppColors.borderDivider, height: 0.5),
            Expanded(
              child: widget.userIds.isEmpty
                  ? Center(child: Text('No ${widget.title} yet', style: AppTextStyles.smMuted))
                  : ListView.builder(
                      controller: scrollCtrl,
                      itemCount: widget.userIds.length,
                      itemBuilder: (context, index) {
                        final uid = widget.userIds[index];
                        final userAsync = ref.watch(userProfileStreamProvider(uid));
                        return userAsync.when(
                          data: (user) {
                            if (user == null) return const SizedBox.shrink();
                            final isSelf = currentUser?.uid == user.uid;
                            final isFollowing = currentUser?.following.contains(user.uid) ?? false;
                            final isBusy = _inFlightUids.contains(user.uid);

                            return ListTile(
                              onTap: () {
                                Navigator.pop(context);
                                context.push('/profile/${user.uid}');
                              },
                              leading: AppAvatar(imageUrl: user.photoURL, radius: 22),
                              title: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      user.username,
                                      style: AppTextStyles.smBold,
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
                                    size: 13,
                                  ),
                                ],
                              ),
                              subtitle: Text(user.displayName, style: AppTextStyles.xsRegular),
                              trailing: (!isSelf && currentUser != null)
                                  ? SizedBox(
                                      height: 32,
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: isFollowing
                                              ? AppColors.elevatedSurface
                                              : AppColors.instagramBlue,
                                          foregroundColor: isFollowing
                                              ? AppColors.primaryText
                                              : Colors.white,
                                          padding: const EdgeInsets.symmetric(horizontal: 16),
                                          elevation: 0,
                                        ),
                                        onPressed: isBusy
                                            ? null
                                            : () => _toggleFollow(currentUser.uid, user.uid, isFollowing),
                                        child: Text(
                                          isFollowing ? 'Following' : 'Follow',
                                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                    )
                                  : null,
                            );
                          },
                          loading: () => const SizedBox.shrink(),
                          error: (_, _) => const SizedBox.shrink(),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
