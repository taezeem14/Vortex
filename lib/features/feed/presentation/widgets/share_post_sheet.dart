import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/utils/image_utils.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../profile/providers/user_providers.dart';
import '../../../groups/providers/group_providers.dart';
import '../../../chats/providers/chat_providers.dart';
import '../../../chats/models/chat_model.dart';

class SharePostSheet extends ConsumerStatefulWidget {
  final String? mediaURL;
  final String caption;
  final String authorUsername;
  final String mediaType; // 'image', 'video', 'text'
  final String shareTextPrefix;

  const SharePostSheet({
    super.key,
    this.mediaURL,
    required this.caption,
    required this.authorUsername,
    required this.mediaType,
    required this.shareTextPrefix,
  });

  @override
  ConsumerState<SharePostSheet> createState() => _SharePostSheetState();
}

class _SharePostSheetState extends ConsumerState<SharePostSheet> {
  final Map<String, bool> _sentStatus = {};
  final Map<String, bool> _loadingStatus = {};

  Future<void> _sendToChat(ChatModel chat, String currentUserUid) async {
    final chatId = chat.chatId;
    setState(() {
      _loadingStatus[chatId] = true;
    });

    try {
      final text = 'Shared a ${widget.mediaType} from @${widget.authorUsername}:\n\n"${widget.caption}"';

      await ref.read(messageRepositoryProvider).sendMessage(
        chatId: chatId,
        senderId: currentUserUid,
        text: text,
        mediaURL: widget.mediaURL,
        mediaType: widget.mediaType,
      );

      if (!mounted) return;
      setState(() {
        _sentStatus[chatId] = true;
        _loadingStatus[chatId] = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingStatus[chatId] = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to share: $e'),
          backgroundColor: AppColors.destructive,
        ),
      );
    }
  }

  void _shareExternally() {
    final caption = widget.caption;
    final mediaUrl = widget.mediaURL ?? '';
    final linkPart = mediaUrl.startsWith('http') ? 'Link: $mediaUrl\n\n' : '';
    final text = '${widget.shareTextPrefix}:\n\n$caption\n\n${linkPart}Shared via Vortex App';

    SharePlus.instance.share(ShareParams(text: text));
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(authStateProvider).value;
    if (currentUser == null) return const SizedBox.shrink();

    final chatsAsync = ref.watch(userChatsProvider);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.secondaryBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderDivider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            
            // Post Preview Section
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Row(
                children: [
                  if (widget.mediaURL != null &&
                      widget.mediaURL!.isNotEmpty &&
                      widget.mediaType == 'image')
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: ImageUtils.buildUniversalImage(
                        widget.mediaURL!,
                        width: 50,
                        height: 50,
                        fit: BoxFit.cover,
                      ),
                    )
                  else if (widget.mediaURL != null && widget.mediaType == 'video')
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Center(
                        child: Icon(Icons.play_circle_fill, color: Colors.white, size: 30),
                      ),
                    )
                  else
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: AppColors.elevatedSurface,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Icon(PhosphorIcons.chatText(), color: AppColors.primaryAccent, size: 24),
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Share ${widget.mediaType == 'video' ? 'Reel' : 'Post'} by @${widget.authorUsername}',
                          style: AppTextStyles.smBold.copyWith(color: AppColors.secondaryAccent),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.caption,
                          style: AppTextStyles.xsRegular.copyWith(color: AppColors.mutedText),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(PhosphorIcons.shareNetwork(), color: AppColors.primaryAccent),
                    onPressed: _shareExternally,
                    tooltip: 'Share Externally',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Divider(color: AppColors.borderDivider, height: 1),
            
            // Chats List
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(
                'Send to Chats',
                style: AppTextStyles.baseBold.copyWith(color: AppColors.secondaryAccent),
              ),
            ),
            
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.4,
                ),
                child: chatsAsync.when(
                  data: (chats) {
                    if (chats.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32.0),
                          child: Text(
                            'No active chats to share with.',
                            style: AppTextStyles.smMuted,
                          ),
                        ),
                      );
                    }
                    
                    return ListView.builder(
                      shrinkWrap: true,
                      itemCount: chats.length,
                      itemBuilder: (context, index) {
                        final chat = chats[index];
                        final isSent = _sentStatus[chat.chatId] ?? false;
                        final isLoading = _loadingStatus[chat.chatId] ?? false;
                        
                        return _buildChatTile(chat, currentUser.uid, isSent, isLoading);
                      },
                    );
                  },
                  loading: () => const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24.0),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                  error: (err, _) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Text('Error loading chats: $err', style: TextStyle(color: AppColors.destructive)),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildChatTile(ChatModel chat, String currentUid, bool isSent, bool isLoading) {
    if (chat.type == 'direct') {
      final recipientUid = chat.participants.firstWhere(
        (uid) => uid != currentUid,
        orElse: () => '',
      );

      if (recipientUid.isEmpty) return const SizedBox.shrink();
      final recipientAsync = ref.watch(userProfileStreamProvider(recipientUid));

      return recipientAsync.when(
        data: (user) {
          if (user == null) return const SizedBox.shrink();
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            leading: AppAvatar(
              imageUrl: user.photoURL,
              isOnline: user.isOnline,
              showOnlineIndicator: true,
              radius: 20,
            ),
            title: Text(
              user.displayName,
              style: AppTextStyles.smBold.copyWith(color: AppColors.secondaryAccent),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: _buildSendButton(chat, currentUid, isSent, isLoading),
          );
        },
        loading: () => ListTile(
          leading: const CircleAvatar(radius: 20, backgroundColor: Colors.transparent),
          title: Container(width: 80, height: 10, color: AppColors.elevatedSurface),
        ),
        error: (_, _) => const SizedBox.shrink(),
      );
    } else {
      final groupAsync = ref.watch(groupDetailsProvider(chat.chatId));

      return groupAsync.when(
        data: (group) {
          if (group == null) return const SizedBox.shrink();
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            leading: CircleAvatar(
              radius: 20,
              backgroundColor: AppColors.elevatedSurface,
              backgroundImage: (group.photoURL != null && group.photoURL!.isNotEmpty)
                  ? ImageUtils.getUniversalImageProvider(group.photoURL!)
                  : null,
              onBackgroundImageError: (group.photoURL != null && group.photoURL!.isNotEmpty)
                  ? (_, _) {}
                  : null,
              child: (group.photoURL == null || group.photoURL!.isEmpty)
                  ? Icon(PhosphorIcons.users(PhosphorIconsStyle.fill), color: AppColors.primaryAccent, size: 18)
                  : null,
            ),
            title: Text(
              group.name,
              style: AppTextStyles.smBold.copyWith(color: AppColors.secondaryAccent),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: _buildSendButton(chat, currentUid, isSent, isLoading),
          );
        },
        loading: () => ListTile(
          leading: const CircleAvatar(radius: 20, backgroundColor: Colors.transparent),
          title: Container(width: 80, height: 10, color: AppColors.elevatedSurface),
        ),
        error: (_, _) => const SizedBox.shrink(),
      );
    }
  }

  Widget _buildSendButton(ChatModel chat, String currentUid, bool isSent, bool isLoading) {
    if (isLoading) {
      return const SizedBox(
        width: 60,
        height: 28,
        child: Center(
          child: SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    if (isSent) {
      return Container(
        width: 60,
        height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.primaryAccent, width: 1),
        ),
        child: Text(
          'Sent',
          style: AppTextStyles.xsBold.copyWith(color: AppColors.primaryAccent),
        ),
      );
    }

    return SizedBox(
      width: 60,
      height: 28,
      child: ElevatedButton(
        onPressed: () => _sendToChat(chat, currentUid),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryAccent,
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Text(
          'Send',
          style: AppTextStyles.xsBold.copyWith(color: Colors.white),
        ),
      ),
    );
  }
}
