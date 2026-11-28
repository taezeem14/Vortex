import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/datetime_extensions.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/verified_badge.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../groups/providers/group_providers.dart';
import '../../../profile/providers/user_providers.dart';
import '../../../status/presentation/widgets/status_ring.dart';
import '../../../status/providers/status_providers.dart';
import '../../models/chat_model.dart';

/// Authentic Instagram DM Thread Row:
/// 56px avatar with Story ring + active dot, clean name + message preview + time,
/// Instagram blue unread dot, and right camera icon!
class ChatListTile extends ConsumerWidget {
  final ChatModel chat;

  const ChatListTile({super.key, required this.chat});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentAuthState = ref.watch(authStateProvider).value;
    if (currentAuthState == null) return const SizedBox.shrink();

    final currentUid = currentAuthState.uid;
    final currentUserDoc = ref.watch(currentUserDocProvider).value;
    final following = currentUserDoc?.following ?? [];

    if (chat.type == 'direct') {
      final recipientUid = chat.participants.firstWhere(
        (uid) => uid != currentUid,
        orElse: () => '',
      );
      if (recipientUid.isEmpty) return const SizedBox.shrink();

      final recipientAsync = ref.watch(userProfileStreamProvider(recipientUid));
      final recipientStatuses = ref.watch(userStatusesProvider(recipientUid)).value ?? [];
      final hasStory = recipientStatuses.isNotEmpty;
      final hasUnseenStory = recipientStatuses.any((s) => !s.viewers.contains(currentUid));

      return recipientAsync.when(
        data: (user) {
          if (user == null) return const SizedBox.shrink();

          final isFollowed = following.contains(user.uid);
          final isOwner = user.username.toLowerCase() == 'taezeem';
          final isBot = user.username.toLowerCase() == 'memebot';
          final isSelf = user.uid == currentUid;
          if (!isSelf && !isFollowed && !isOwner && !isBot) {
            return const SizedBox.shrink();
          }

          final unread = chat.unreadCount[currentUid] ?? 0;
          final lastMsgTime = chat.lastMessage?.timestamp;
          final lastMsgText = chat.lastMessage?.text ?? (user.isOnline ? 'Active now' : 'Tap to chat');
          final timeStr = lastMsgTime != null ? ' · ${lastMsgTime.toSmartFormat()}' : '';

          return InkWell(
            onTap: () => context.push('/chat/${chat.chatId}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: hasStory ? () => context.push('/status/${user.uid}') : null,
                    child: StatusRing(
                      hasStory: hasStory,
                      hasUnseen: hasUnseenStory,
                      strokeWidth: 2,
                      padding: 2,
                      child: AppAvatar(
                        imageUrl: user.photoURL,
                        isOnline: user.isOnline,
                        showOnlineIndicator: true,
                        radius: 26,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                user.displayName,
                                style: unread > 0 ? AppTextStyles.smBold : AppTextStyles.smRegular.copyWith(fontWeight: FontWeight.w500),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            VerifiedBadge(
                              isVerified: user.isVerified,
                              username: user.username,
                              isAdminUser: user.isAdmin,
                              size: 13,
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                lastMsgText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: unread > 0
                                    ? AppTextStyles.xsBold.copyWith(color: AppColors.primaryText, fontSize: 13)
                                    : AppTextStyles.xsRegular.copyWith(fontSize: 13),
                              ),
                            ),
                            if (timeStr.isNotEmpty)
                              Text(
                                timeStr,
                                style: AppTextStyles.xsRegular.copyWith(fontSize: 12.5),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (unread > 0)
                    Container(
                      width: 9,
                      height: 9,
                      margin: const EdgeInsets.only(right: 12),
                      decoration: const BoxDecoration(
                        color: AppColors.instagramBlue,
                        shape: BoxShape.circle,
                      ),
                    ),
                  Icon(
                    PhosphorIcons.camera(),
                    color: unread > 0 ? AppColors.primaryText : AppColors.mutedText,
                    size: 24,
                  ),
                ],
              ),
            ),
          );
        },
        loading: () => const SizedBox.shrink(),
        error: (_, _) => const SizedBox.shrink(),
      );
    } else {
      final groupAsync = ref.watch(groupDetailsProvider(chat.chatId));
      return groupAsync.when(
        data: (group) {
          if (group == null) return const SizedBox.shrink();
          final unread = chat.unreadCount[currentUid] ?? 0;
          final lastMsgTime = chat.lastMessage?.timestamp;
          final lastMsgText = chat.lastMessage?.text ?? '${group.members.length} members';
          final timeStr = lastMsgTime != null ? ' · ${lastMsgTime.toSmartFormat()}' : '';

          return InkWell(
            onTap: () => context.push('/group-chat/${chat.chatId}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: AppColors.elevatedSurface,
                    backgroundImage: group.photoURL != null ? NetworkImage(group.photoURL!) : null,
                    child: group.photoURL == null
                        ? Icon(PhosphorIcons.users(PhosphorIconsStyle.fill), color: AppColors.primaryText, size: 24)
                        : null,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          group.name,
                          style: unread > 0 ? AppTextStyles.smBold : AppTextStyles.smRegular.copyWith(fontWeight: FontWeight.w500),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '$lastMsgText$timeStr',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: unread > 0 ? AppTextStyles.xsBold.copyWith(fontSize: 13) : AppTextStyles.xsRegular.copyWith(fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  if (unread > 0)
                    Container(
                      width: 9,
                      height: 9,
                      decoration: const BoxDecoration(color: AppColors.instagramBlue, shape: BoxShape.circle),
                    ),
                ],
              ),
            ),
          );
        },
        loading: () => const SizedBox.shrink(),
        error: (_, _) => const SizedBox.shrink(),
      );
    }
  }
}
