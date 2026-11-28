import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/verified_badge.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../providers/user_providers.dart';

/// Authentic Instagram Followers / Following Modal Sheet with Follow/Following buttons.
class FollowListSheet extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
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
              child: Text(title, style: AppTextStyles.mdBold),
            ),
            Divider(color: AppColors.borderDivider, height: 0.5),
            Expanded(
              child: userIds.isEmpty
                  ? Center(child: Text('No $title yet', style: AppTextStyles.smMuted))
                  : ListView.builder(
                      controller: scrollCtrl,
                      itemCount: userIds.length,
                      itemBuilder: (context, index) {
                        final uid = userIds[index];
                        final userAsync = ref.watch(userProfileStreamProvider(uid));
                        return userAsync.when(
                          data: (user) {
                            if (user == null) return const SizedBox.shrink();
                            final isSelf = currentUser?.uid == user.uid;
                            final isFollowing = currentUser?.following.contains(user.uid) ?? false;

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
                                        onPressed: () {
                                          if (isFollowing) {
                                            ref.read(userRepositoryProvider).unfollowUser(currentUser.uid, user.uid);
                                          } else {
                                            ref.read(userRepositoryProvider).followUser(currentUser.uid, user.uid);
                                          }
                                        },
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
