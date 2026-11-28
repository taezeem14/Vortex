import 'dart:io';
import 'package:flutter/material.dart';
import '../../../../core/utils/image_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/error_widget.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../chats/models/message_model.dart';
import '../../../chats/presentation/widgets/message_bubble.dart';
import '../../../chats/presentation/widgets/message_input.dart';
import '../../../chats/presentation/widgets/typing_indicator.dart';
import '../../../chats/providers/chat_providers.dart';
import '../../../profile/providers/user_providers.dart';
import '../../providers/group_providers.dart';
import '../../models/group_model.dart';

class GroupChatScreen extends ConsumerStatefulWidget {
  final String groupId;

  const GroupChatScreen({
    super.key,
    required this.groupId,
  });

  @override
  ConsumerState<GroupChatScreen> createState() => _GroupChatScreenState();
}

class _GroupChatScreenState extends ConsumerState<GroupChatScreen> {
  final ScrollController _scrollController = ScrollController();
  MessageModel? _replyingToMessage;
  bool _isUploading = false;
  double _uploadProgress = 0.0;
  bool _showMentionPanel = false;
  int _previousMessageCount = 0;

  @override
  void initState() {
    super.initState();
    _markAsRead();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _markAsRead() {
    Future.microtask(() {
      final currentUser = ref.read(authStateProvider).value;
      if (currentUser != null) {
        ref.read(chatRepositoryProvider).markChatAsRead(widget.groupId, currentUser.uid);
      }
    });
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 100,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _handleSendText(String text) async {
    final currentUser = ref.read(authStateProvider).value;
    if (currentUser == null) return;

    final String? replyToId = _replyingToMessage?.messageId;

    setState(() {
      _replyingToMessage = null;
      _showMentionPanel = false;
    });

    try {
      await ref.read(messageRepositoryProvider).sendMessage(
        chatId: widget.groupId,
        senderId: currentUser.uid,
        text: text,
        replyTo: replyToId,
      );
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send message: $e'), backgroundColor: AppColors.destructive),
        );
      }
    }
  }

  Future<void> _handleSendMedia(File file, String type) async {
    final currentUser = ref.read(authStateProvider).value;
    if (currentUser == null) return;

    setState(() {
      _isUploading = true;
      _uploadProgress = 0.1;
    });

    try {
      final fileName = file.path.split(RegExp(r'[/\\]')).last;
      final storagePath = 'groups/${widget.groupId}/media/${DateTime.now().millisecondsSinceEpoch}_$fileName';
      final downloadUrl = await ref.read(messageRepositoryProvider).uploadMedia(file, storagePath);

      if (mounted) {
        setState(() {
          _uploadProgress = 0.9;
        });
      }

      await ref.read(messageRepositoryProvider).sendMessage(
        chatId: widget.groupId,
        senderId: currentUser.uid,
        mediaURL: downloadUrl,
        mediaType: type,
        replyTo: _replyingToMessage?.messageId,
      );

      if (mounted) {
        setState(() {
          _replyingToMessage = null;
        });
      }
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload failed: $e'), backgroundColor: AppColors.destructive),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
          _uploadProgress = 0.0;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(authStateProvider).value;
    if (currentUser == null) return const Scaffold(body: Center(child: Text('Not Authenticated')));

    final groupDetailsAsync = ref.watch(groupDetailsProvider(widget.groupId));
    final messagesAsync = ref.watch(chatMessagesProvider(widget.groupId));
    final typingMapAsync = ref.watch(chatTypingProvider(widget.groupId));

    return Scaffold(
      backgroundColor: AppColors.primaryBackground,
      appBar: AppBar(
        backgroundColor: AppColors.secondaryBackground,
        leading: IconButton(
          icon: Icon(PhosphorIcons.caretLeft(), color: AppColors.secondaryAccent),
          onPressed: () => context.pop(),
        ),
        title: groupDetailsAsync.when(
          data: (group) {
            if (group == null) return const Text('Group Chat');

            return GestureDetector(
              onTap: () => context.push('/group-info/${group.groupId}'),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: AppColors.elevatedSurface,
                    backgroundImage: group.photoURL != null ? ImageUtils.getUniversalImageProvider(group.photoURL!) : null,
                    child: group.photoURL == null
                        ? Icon(PhosphorIcons.users(), color: AppColors.primaryAccent, size: 18)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(group.name, style: AppTextStyles.baseBold),
                        Text(
                          '${group.members.length} members',
                          style: AppTextStyles.xsRegular.copyWith(color: AppColors.mutedText),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
          loading: () => const Text('Loading group...'),
          error: (_, _) => const Text('Group Chat'),
        ),
      ),
      body: Column(
        children: [
          if (_isUploading)
            LinearProgressIndicator(
              value: _uploadProgress,
              backgroundColor: AppColors.secondaryBackground,
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryAccent),
            ),
          Expanded(
            child: messagesAsync.when(
              data: (messages) {
                if (messages.length > _previousMessageCount) {
                  _previousMessageCount = messages.length;
                  WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
                } else if (messages.length < _previousMessageCount) {
                  _previousMessageCount = messages.length;
                }

                if (messages.isEmpty) {
                  return Center(
                    child: Text(
                      'Welcome to the group chat!',
                      style: AppTextStyles.smMuted,
                    ),
                  );
                }

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    final isMe = msg.senderId == currentUser.uid;
                    final authorAsync = ref.watch(userProfileStreamProvider(msg.senderId));

                    return Column(
                      crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                      children: [
                        if (!isMe)
                          Padding(
                            padding: const EdgeInsets.only(left: 20.0, top: 4.0),
                            child: authorAsync.when(
                              data: (user) => Text(
                                user != null ? '@${user.username}' : 'User',
                                style: AppTextStyles.xsBold.copyWith(color: AppColors.primaryAccent),
                              ),
                              loading: () => const SizedBox.shrink(),
                              error: (_, _) => const SizedBox.shrink(),
                            ),
                          ),
                        MessageBubble(
                          message: msg,
                          isMe: isMe,
                          onSwipeToReply: () {
                            setState(() {
                              _replyingToMessage = msg;
                            });
                          },
                          onReactionSelected: (emoji) {
                            ref.read(messageRepositoryProvider).addMessageReaction(
                              chatId: widget.groupId,
                              messageId: msg.messageId,
                              uid: currentUser.uid,
                              emoji: emoji,
                            );
                          },
                          onDelete: () {
                            ref.read(messageRepositoryProvider).deleteMessage(
                              widget.groupId,
                              msg.messageId,
                            );
                          },
                        ),
                      ],
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => AppErrorWidget(
                message: err.toString(),
                onRetry: () => ref.refresh(chatMessagesProvider(widget.groupId)),
              ),
            ),
          ),
          typingMapAsync.when(
            data: (typingMap) {
              final othersTyping = typingMap.entries
                  .where((e) => e.key != currentUser.uid && e.value)
                  .map((e) => e.key)
                  .toList();

              if (othersTyping.isEmpty) return const SizedBox.shrink();
              return const Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.only(left: 16.0, bottom: 8.0),
                  child: TypingIndicator(),
                ),
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
          
          if (_showMentionPanel) _buildMentionPanel(groupDetailsAsync),

          Builder(
            builder: (_) {
              final group = groupDetailsAsync.value;
              final restricted = group != null &&
                  group.settings.onlyAdminsCanMessage &&
                  !group.admins.contains(currentUser.uid);
              if (restricted) {
                return SafeArea(
                  top: false,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    color: AppColors.secondaryBackground,
                    child: Text(
                      'Only group admins can send messages',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.xsRegular.copyWith(color: AppColors.mutedText),
                    ),
                  ),
                );
              }
              return MessageInput(
                chatId: widget.groupId,
                replyText: _replyingToMessage?.text,
                onCancelReply: () {
                  setState(() {
                    _replyingToMessage = null;
                  });
                },
                onSendText: _handleSendText,
                onSendMedia: _handleSendMedia,
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMentionPanel(AsyncValue<GroupModel?> groupDetailsAsync) {
    return groupDetailsAsync.when(
      data: (group) {
        if (group == null) return const SizedBox.shrink();

        return Container(
          constraints: const BoxConstraints(maxHeight: 150),
          decoration: BoxDecoration(
            color: AppColors.elevatedSurface,
            border: Border(
              top: BorderSide(color: AppColors.borderDivider, width: 0.5),
            ),
          ),
          child: ListView.builder(
            itemCount: group.members.length,
            itemBuilder: (context, index) {
              final memberUid = group.members[index];
              final memberAsync = ref.watch(userProfileStreamProvider(memberUid));

              return memberAsync.when(
                data: (user) {
                  if (user == null) return const SizedBox.shrink();

                  return ListTile(
                    dense: true,
                    leading: AppAvatar(imageUrl: user.photoURL, radius: 14),
                    title: Text(user.displayName, style: AppTextStyles.smBold),
                    subtitle: Text('@${user.username}', style: AppTextStyles.xsRegular),
                    onTap: () {
                      setState(() {
                        _showMentionPanel = false;
                      });
                    },
                  );
                },
                loading: () => const SizedBox.shrink(),
                error: (_, _) => const SizedBox.shrink(),
              );
            },
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
    );
  }
}
