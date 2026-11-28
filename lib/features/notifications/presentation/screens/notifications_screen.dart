import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/image_utils.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/error_widget.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../feed/presentation/widgets/post_card.dart';
import '../../../feed/providers/feed_providers.dart';
import '../../../profile/providers/user_providers.dart';
import '../../models/notification_model.dart';
import '../../providers/notification_providers.dart';

/// Authentic Instagram Notifications (Activity) Screen grouped by Today / This week / Earlier
/// with inline Follow buttons and square post thumbnails.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsAsync = ref.watch(userNotificationsProvider);
    final repo = ref.read(notificationRepositoryProvider);
    final currentUser = ref.watch(authStateProvider).value;

    return Scaffold(
      backgroundColor: AppColors.primaryBackground,
      appBar: AppBar(
        backgroundColor: AppColors.primaryBackground,
        elevation: 0,
        leading: IconButton(
          icon: Icon(PhosphorIcons.caretLeft(), color: AppColors.primaryText),
          onPressed: () => context.pop(),
        ),
        title: Text('Notifications', style: AppTextStyles.lgBold),
        actions: [
          if (currentUser != null)
            TextButton(
              onPressed: () async {
                await repo.clearNotifications(currentUser.uid);
                if (context.mounted) context.showSnackBar('Notifications cleared');
              },
              child: Text('Clear', style: AppTextStyles.smBold.copyWith(color: AppColors.instagramBlue)),
            ),
        ],
      ),
      body: notificationsAsync.when(
        data: (notifications) {
          if (notifications.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(PhosphorIcons.heart(), size: 54, color: AppColors.mutedText),
                  const SizedBox(height: 14),
                  Text('Activity On Your Posts', style: AppTextStyles.baseBold),
                  const SizedBox(height: 6),
                  Text(
                    'When someone likes, comments, or follows you, you\'ll see it here.',
                    style: AppTextStyles.smMuted,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          }

          final now = DateTime.now();
          final today = <NotificationModel>[];
          final thisWeek = <NotificationModel>[];
          final earlier = <NotificationModel>[];

          for (final n in notifications) {
            final diff = now.difference(n.timestamp);
            if (diff.inHours < 24) {
              today.add(n);
            } else if (diff.inDays < 7) {
              thisWeek.add(n);
            } else {
              earlier.add(n);
            }
          }

          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              if (today.isNotEmpty) ...[_groupHeader('Today'), ...today.map((n) => _NotificationRow(notification: n))],
              if (thisWeek.isNotEmpty) ...[_groupHeader('This week'), ...thisWeek.map((n) => _NotificationRow(notification: n))],
              if (earlier.isNotEmpty) ...[_groupHeader('Earlier'), ...earlier.map((n) => _NotificationRow(notification: n))],
            ],
          );
        },
        loading: () => Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.mutedText)),
        error: (err, _) => AppErrorWidget(
          message: err.toString(),
          onRetry: () => ref.refresh(userNotificationsProvider),
        ),
      ),
    );
  }

  Widget _groupHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Text(title, style: AppTextStyles.baseBold),
    );
  }
}

class _NotificationRow extends ConsumerWidget {
  final NotificationModel notification;

  const _NotificationRow({required this.notification});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(notificationRepositoryProvider);
    final currentUserDoc = ref.watch(currentUserDocProvider).value;
    final isFollowing = currentUserDoc?.following.contains(notification.senderId) ?? false;

    return InkWell(
      onTap: () {
        if (!notification.isRead) repo.markAsRead(notification.notificationId);
        if (notification.type == 'follow') {
          context.push('/profile/${notification.senderId}');
        } else if (notification.type == 'message' && notification.chatId != null) {
          context.push('/chat/${notification.chatId}');
        } else if (notification.postId != null) {
          final posts = ref.read(feedPostsProvider).value ?? [];
          final match = posts.where((p) => p.postId == notification.postId).firstOrNull;
          if (match != null) {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: AppColors.primaryBackground,
              builder: (_) => DraggableScrollableSheet(
                initialChildSize: 0.82,
                expand: false,
                builder: (_, ctrl) => SingleChildScrollView(controller: ctrl, child: PostCard(post: match)),
              ),
            );
          }
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            GestureDetector(
              onTap: () => context.push('/profile/${notification.senderId}'),
              child: AppAvatar(imageUrl: notification.senderPhoto, radius: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: RichText(
                text: TextSpan(
                  children: [
                    TextSpan(text: '${notification.senderName} ', style: AppTextStyles.smBold),
                    TextSpan(text: '${notification.message} ', style: AppTextStyles.smRegular),
                    TextSpan(
                      text: timeago.format(notification.timestamp, locale: 'en_short'),
                      style: AppTextStyles.xsRegular,
                    ),
                  ],
                ),
              ),
            ),
            if (notification.type == 'follow' && currentUserDoc != null)
              SizedBox(
                height: 32,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isFollowing ? AppColors.elevatedSurface : AppColors.instagramBlue,
                    foregroundColor: isFollowing ? AppColors.primaryText : Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    elevation: 0,
                  ),
                  onPressed: () {
                    if (isFollowing) {
                      ref.read(userRepositoryProvider).unfollowUser(currentUserDoc.uid, notification.senderId);
                    } else {
                      ref.read(userRepositoryProvider).followUser(currentUserDoc.uid, notification.senderId);
                    }
                  },
                  child: Text(isFollowing ? 'Following' : 'Follow', style: const TextStyle(fontSize: 12.5)),
                ),
              )
            else if (notification.postId != null)
              _PostThumb(postId: notification.postId!),
          ],
        ),
      ),
    );
  }
}

class _PostThumb extends ConsumerWidget {
  final String postId;

  const _PostThumb({required this.postId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final posts = ref.watch(feedPostsProvider).value ?? [];
    final post = posts.where((p) => p.postId == postId).firstOrNull;
    if (post == null || post.mediaURLs.isEmpty) return const SizedBox.shrink();

    return Container(
      width: 44,
      height: 44,
      margin: const EdgeInsets.only(left: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        image: DecorationImage(
          image: ImageUtils.getUniversalImageProvider(post.mediaURLs.first),
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}
