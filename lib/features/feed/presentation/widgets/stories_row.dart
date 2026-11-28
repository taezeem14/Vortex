import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../profile/models/user_model.dart';
import '../../../profile/providers/user_providers.dart';
import '../../../status/presentation/widgets/status_ring.dart';
import '../../../status/providers/status_providers.dart';

/// Authentic Instagram Stories Row with rainbow gradient rings,
/// Close Friends green rings, and blue '+' add-story badge on 'Your story'.
class StoriesRow extends ConsumerWidget {
  final VoidCallback? onCreateStoryTap;
  final Function(String uid)? onStoryTap;

  const StoriesRow({
    super.key,
    this.onCreateStoryTap,
    this.onStoryTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentUserDoc = ref.watch(currentUserDocProvider).value;
    final usersAsync = ref.watch(allUsersProvider);
    final myStatuses = currentUserDoc != null
        ? (ref.watch(userStatusesProvider(currentUserDoc.uid)).value ?? [])
        : const [];
    final hasMyStory = myStatuses.isNotEmpty;
    final isMyCloseFriends = myStatuses.any((s) => s.isCloseFriends);

    return Container(
      height: 112,
      decoration: BoxDecoration(
        color: AppColors.primaryBackground,
        border: Border(
          bottom: BorderSide(color: AppColors.borderDivider, width: 0.4),
        ),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          if (currentUserDoc != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: () {
                  if (hasMyStory) {
                    onStoryTap?.call(currentUserDoc.uid);
                  } else {
                    onCreateStoryTap?.call();
                  }
                },
                onLongPress: onCreateStoryTap,
                child: SizedBox(
                  width: 76,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          StatusRing(
                            hasStory: hasMyStory,
                            hasUnseen: hasMyStory,
                            isCloseFriends: isMyCloseFriends,
                            segmentsCount: myStatuses.length,
                            child: AppAvatar(
                              imageUrl: currentUserDoc.photoURL,
                              radius: 31,
                            ),
                          ),
                          Positioned(
                            right: 1,
                            bottom: 1,
                            child: GestureDetector(
                              onTap: onCreateStoryTap,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: AppColors.instagramBlue,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.primaryBackground,
                                    width: 2.2,
                                  ),
                                ),
                                padding: const EdgeInsets.all(2.5),
                                child: const Icon(
                                  Icons.add,
                                  color: Colors.white,
                                  size: 13,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Your story',
                        style: AppTextStyles.xsRegular.copyWith(
                          color: AppColors.mutedText,
                          fontSize: 11.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          usersAsync.when(
            data: (users) {
              final otherUsers = users.where((u) {
                final isSelf = u.uid == currentUserDoc?.uid;
                final isFollowed = currentUserDoc?.following.contains(u.uid) == true;
                final isOwner = u.username.toLowerCase() == 'taezeem';
                final isBot = u.username.toLowerCase() == 'memebot';
                return !isSelf && (isFollowed || isOwner || isBot);
              }).toList();
              return Row(
                children: otherUsers.map((user) {
                  return OtherUserStoryTile(
                    user: user,
                    currentUserUid: currentUserDoc?.uid,
                    onStoryTap: onStoryTap,
                  );
                }).toList(),
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class OtherUserStoryTile extends ConsumerWidget {
  final UserModel user;
  final String? currentUserUid;
  final Function(String uid)? onStoryTap;

  const OtherUserStoryTile({
    super.key,
    required this.user,
    this.currentUserUid,
    this.onStoryTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusesAsync = ref.watch(userStatusesProvider(user.uid));

    return statusesAsync.when(
      data: (statuses) {
        if (statuses.isEmpty) return const SizedBox.shrink();

        final hasUnseen = statuses.any((s) => !s.viewers.contains(currentUserUid));
        final isCloseFriends = statuses.any((s) => s.isCloseFriends);

        return Padding(
          padding: const EdgeInsets.only(right: 12),
          child: GestureDetector(
            onTap: () => onStoryTap?.call(user.uid),
            child: SizedBox(
              width: 76,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  StatusRing(
                    hasStory: true,
                    hasUnseen: hasUnseen,
                    isCloseFriends: isCloseFriends,
                    segmentsCount: statuses.length,
                    child: AppAvatar(
                      imageUrl: user.photoURL,
                      radius: 31,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    user.username,
                    style: AppTextStyles.xsRegular.copyWith(
                      color: hasUnseen ? AppColors.primaryText : AppColors.mutedText,
                      fontSize: 11.5,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
    );
  }
}
