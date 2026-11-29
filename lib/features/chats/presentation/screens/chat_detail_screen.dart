import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/error_widget.dart';
import '../../../../core/widgets/verified_badge.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../calls/data/call_repository.dart';
import '../../../calls/models/call_model.dart';
import '../../../groups/providers/group_providers.dart';
import '../../../music/models/song_model.dart';
import '../../../profile/providers/user_providers.dart';
import '../../models/chat_model.dart';
import '../../models/message_model.dart';
import '../../providers/chat_providers.dart';
import '../widgets/message_bubble.dart';
import '../widgets/message_input.dart';
import '../widgets/typing_indicator.dart';

abstract class ChatListItem {}

class DateSeparatorItem extends ChatListItem {
  final String dateString;
  DateSeparatorItem(this.dateString);
}

class MessageItem extends ChatListItem {
  final MessageModel message;
  MessageItem(this.message);
}

/// Authentic Instagram Direct Message Conversation Screen:
/// Clean header with Calls + Chat Theme picker, customizable gradient sent bubbles,
/// double-tap ❤️ reaction, Sine playable Music Card messages, and pinned banner.
class ChatDetailScreen extends ConsumerStatefulWidget {
  final String chatId;

  const ChatDetailScreen({super.key, required this.chatId});

  @override
  ConsumerState<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends ConsumerState<ChatDetailScreen> {
  final ScrollController _scrollController = ScrollController();
  MessageModel? _replyingToMessage;
  bool _isUploading = false;
  double _uploadProgress = 0.0;
  final List<MessageModel> _optimisticMessages = [];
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
        ref.read(chatRepositoryProvider).markChatAsRead(widget.chatId, currentUser.uid);
      }
    });
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    }
  }

  List<ChatListItem> _groupMessages(List<MessageModel> messages) {
    final List<ChatListItem> items = [];
    if (messages.isEmpty) return items;
    DateTime? lastDate;

    for (var message in messages) {
      final messageDate = DateTime(message.timestamp.year, message.timestamp.month, message.timestamp.day);
      if (lastDate == null || messageDate != lastDate) {
        lastDate = messageDate;
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final yesterday = DateTime(now.year, now.month, now.day - 1);
        final dateStr = messageDate == today
            ? 'Today'
            : messageDate == yesterday
                ? 'Yesterday'
                : DateFormat('MMM d, yyyy').format(message.timestamp);
        items.add(DateSeparatorItem(dateStr));
      }
      items.add(MessageItem(message));
    }
    return items;
  }

  Future<File> _compressImage(File file) async {
    if (kIsWeb) return file;
    final filePath = file.absolute.path;
    final lastIndex = filePath.lastIndexOf(RegExp(r'.png|.jpg|.jpeg'));
    if (lastIndex == -1) return file;
    final outPath = '${filePath.substring(0, lastIndex)}_compressed.jpg';
    try {
      final result = await FlutterImageCompress.compressAndGetFile(
        file.absolute.path,
        outPath,
        quality: 45,
        minWidth: 800,
        minHeight: 800,
      );
      if (result != null) return File(result.path);
    } catch (_) {}
    return file;
  }

  Future<void> _handleSendText(String text) async {
    final currentUser = ref.read(authStateProvider).value;
    if (currentUser == null) return;

    final String? replyToId = _replyingToMessage?.messageId;
    final tempId = FirebaseFirestore.instance.collection('chats').doc().id;

    final optMessage = MessageModel(
      messageId: tempId,
      senderId: currentUser.uid,
      text: text,
      status: 'sending',
      timestamp: DateTime.now(),
      reactions: {},
      isDeleted: false,
      replyTo: replyToId,
    );

    setState(() {
      _replyingToMessage = null;
      _optimisticMessages.add(optMessage);
    });

    try {
      await ref.read(messageRepositoryProvider).sendMessage(
            chatId: widget.chatId,
            senderId: currentUser.uid,
            text: text,
            replyTo: replyToId,
            messageId: tempId,
          );
    } catch (e) {
      if (mounted) {
        setState(() => _optimisticMessages.removeWhere((m) => m.messageId == tempId));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send: $e'), backgroundColor: AppColors.destructive),
        );
      }
    }
    _scrollToBottom();
  }

  Future<void> _handleSendMusic(SelectedMusicClip clip) async {
    final currentUser = ref.read(authStateProvider).value;
    if (currentUser == null) return;
    final replyToId = _replyingToMessage?.messageId;
    setState(() => _replyingToMessage = null);

    try {
      await ref.read(messageRepositoryProvider).sendMessage(
            chatId: widget.chatId,
            senderId: currentUser.uid,
            text: '🎵 ${clip.song.title} • ${clip.song.artist}',
            mediaURL: jsonEncode(clip.toMap()),
            mediaType: 'music',
            replyTo: replyToId,
          );
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send music: $e'), backgroundColor: AppColors.destructive),
        );
      }
    }
  }

  Future<void> _handleSendMedia(File file, String type) async {
    final currentUser = ref.read(authStateProvider).value;
    if (currentUser == null) return;

    final String? replyToId = _replyingToMessage?.messageId;
    final tempId = FirebaseFirestore.instance.collection('chats').doc().id;

    final optMessage = MessageModel(
      messageId: tempId,
      senderId: currentUser.uid,
      mediaURL: file.path,
      mediaType: type,
      status: 'sending',
      timestamp: DateTime.now(),
      reactions: {},
      isDeleted: false,
      replyTo: replyToId,
    );

    setState(() {
      _isUploading = true;
      _uploadProgress = 0.15;
      _replyingToMessage = null;
      _optimisticMessages.add(optMessage);
    });

    try {
      File fileToUpload = type == 'image' ? await _compressImage(file) : file;
      if (mounted) setState(() => _uploadProgress = 0.45);
      final storagePath =
          'chats/${widget.chatId}/media/${DateTime.now().millisecondsSinceEpoch}_${fileToUpload.path.split(Platform.pathSeparator).last}';
      final downloadUrl = await ref.read(messageRepositoryProvider).uploadMedia(fileToUpload, storagePath);
      if (mounted) setState(() => _uploadProgress = 0.9);
      await ref.read(messageRepositoryProvider).sendMessage(
            chatId: widget.chatId,
            senderId: currentUser.uid,
            mediaURL: downloadUrl,
            mediaType: type,
            replyTo: replyToId,
            messageId: tempId,
          );
    } catch (e) {
      if (mounted) {
        setState(() => _optimisticMessages.removeWhere((m) => m.messageId == tempId));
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
    _scrollToBottom();
  }

  void _showThemePicker(String currentTheme) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.secondaryBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Chat Theme', style: AppTextStyles.mdBold),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  alignment: WrapAlignment.center,
                  children: AppColors.dmChatThemes.entries.map((entry) {
                    final selected = entry.key == currentTheme;
                    return GestureDetector(
                      onTap: () {
                        ref.read(chatRepositoryProvider).updateChatTheme(widget.chatId, entry.key);
                        Navigator.pop(ctx);
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(colors: entry.value),
                              border: selected ? Border.all(color: Colors.white, width: 2.5) : null,
                            ),
                            child: selected ? const Icon(Icons.check, color: Colors.white, size: 22) : null,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            entry.key[0].toUpperCase() + entry.key.substring(1),
                            style: AppTextStyles.xsRegular,
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _initiateCall(String callerUid, String receiverUid) async {
    try {
      final callerUser = await ref.read(userProfileStreamProvider(callerUid).future);
      final receiverUser = await ref.read(userProfileStreamProvider(receiverUid).future);
      if (callerUser == null || receiverUser == null) return;

      final callId = FirebaseFirestore.instance.collection('calls').doc().id;
      final call = CallModel(
        callId: callId,
        callerId: callerUid,
        callerName: callerUser.displayName,
        callerPhoto: callerUser.photoURL,
        receiverId: receiverUid,
        receiverName: receiverUser.displayName,
        receiverPhoto: receiverUser.photoURL,
        status: 'dialled',
        timestamp: DateTime.now(),
      );
      await CallRepository().makeCall(call);
      if (mounted) context.push('/call/$callId');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to start call: $e'), backgroundColor: AppColors.destructive),
        );
      }
    }
  }

  Widget _buildHeader(ChatModel chat, String currentUid) {
    if (chat.type == 'direct') {
      final recipientUid = chat.participants.firstWhere((uid) => uid != currentUid, orElse: () => '');
      if (recipientUid.isEmpty) return const Text('Direct');
      final recipientAsync = ref.watch(userProfileStreamProvider(recipientUid));

      return recipientAsync.when(
        data: (user) {
          if (user == null) return const Text('Direct');
          return GestureDetector(
            onTap: () => context.push('/profile/${user.uid}'),
            behavior: HitTestBehavior.opaque,
            child: Row(
              children: [
                AppAvatar(
                  imageUrl: user.photoURL,
                  isOnline: user.isOnline,
                  showOnlineIndicator: true,
                  radius: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              user.displayName,
                              style: AppTextStyles.smBold.copyWith(fontSize: 15),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          VerifiedBadge(isVerified: user.isVerified, username: user.username, size: 13),
                        ],
                      ),
                      Text(
                        user.isOnline ? 'Active now' : '@${user.username}',
                        style: AppTextStyles.xsRegular.copyWith(fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => const Text('Loading...'),
        error: (_, _) => const Text('Direct'),
      );
    } else {
      final groupAsync = ref.watch(groupDetailsProvider(chat.chatId));
      return groupAsync.when(
        data: (group) {
          if (group == null) return const Text('Group');
          return GestureDetector(
            onTap: () => context.push('/group-info/${group.groupId}'),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.elevatedSurface,
                  backgroundImage: (group.photoURL != null && group.photoURL!.isNotEmpty)
                      ? NetworkImage(group.photoURL!)
                      : null,
                  onBackgroundImageError: (group.photoURL != null && group.photoURL!.isNotEmpty)
                      ? (_, _) {}
                      : null,
                  child: (group.photoURL == null || group.photoURL!.isEmpty)
                      ? Icon(PhosphorIcons.users(), color: AppColors.primaryText, size: 18)
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(group.name, style: AppTextStyles.smBold.copyWith(fontSize: 15)),
                      Text('${group.members.length} members', style: AppTextStyles.xsRegular),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => const Text('Loading...'),
        error: (_, _) => const Text('Group'),
      );
    }
  }

  Widget _buildPinnedBanner(ChatModel chat) {
    final pinned = chat.pinnedMessage;
    if (pinned == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.secondaryBackground,
        border: Border(bottom: BorderSide(color: AppColors.borderDivider, width: 0.5)),
      ),
      child: Row(
        children: [
          Icon(PhosphorIcons.pushPin(PhosphorIconsStyle.fill), color: AppColors.instagramBlue, size: 15),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              pinned.text.isNotEmpty ? pinned.text : '[Attachment]',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.xsRegular.copyWith(color: AppColors.primaryText),
            ),
          ),
          GestureDetector(
            onTap: () => ref.read(messageRepositoryProvider).unpinMessage(widget.chatId, pinned.messageId),
            child: Icon(PhosphorIcons.x(), size: 16, color: AppColors.mutedText),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(authStateProvider).value;
    if (currentUser == null) return const Scaffold(body: Center(child: Text('Not authenticated')));

    final chatsListAsync = ref.watch(userChatsProvider);
    final messagesAsync = ref.watch(chatMessagesProvider(widget.chatId));
    final typingMapAsync = ref.watch(chatTypingProvider(widget.chatId));

    final currentChat = chatsListAsync.value?.firstWhere(
      (c) => c.chatId == widget.chatId,
      orElse: () => ChatModel(chatId: widget.chatId, type: 'direct', participants: [currentUser.uid]),
    );
    final themeKey = currentChat?.themeKey ?? 'default';

    // Clear incoming unread count while user is actively viewing this chat.
    if (currentChat != null && (currentChat.unreadCount[currentUser.uid] ?? 0) > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(chatRepositoryProvider).markChatAsRead(widget.chatId, currentUser.uid);
        }
      });
    }

    return Scaffold(
      backgroundColor: AppColors.primaryBackground,
      appBar: AppBar(
        backgroundColor: AppColors.primaryBackground,
        elevation: 0,
        leading: IconButton(
          icon: Icon(PhosphorIcons.caretLeft(), color: AppColors.primaryText),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/chats');
            }
          },
        ),
        titleSpacing: 0,
        title: currentChat != null ? _buildHeader(currentChat, currentUser.uid) : const Text('Direct'),
        actions: [
          if (currentChat != null && currentChat.type == 'direct') ...[
            Builder(builder: (context) {
              final recipientUid = currentChat.participants
                  .firstWhere((uid) => uid != currentUser.uid, orElse: () => '');
              if (recipientUid.isEmpty) return const SizedBox.shrink();
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(PhosphorIcons.phone(), color: AppColors.primaryText, size: 22),
                    onPressed: () => _initiateCall(currentUser.uid, recipientUid),
                  ),
                  IconButton(
                    icon: Icon(PhosphorIcons.videoCamera(), color: AppColors.primaryText, size: 23),
                    onPressed: () => _initiateCall(currentUser.uid, recipientUid),
                  ),
                ],
              );
            }),
          ],
          IconButton(
            icon: Icon(PhosphorIcons.palette(), color: AppColors.primaryText, size: 22),
            tooltip: 'Chat Theme',
            onPressed: () => _showThemePicker(themeKey),
          ),
        ],
      ),
      body: Column(
        children: [
          if (currentChat != null) _buildPinnedBanner(currentChat),
          if (_isUploading)
            LinearProgressIndicator(
              value: _uploadProgress,
              backgroundColor: AppColors.elevatedSurface,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.instagramBlue),
            ),
          Expanded(
            child: messagesAsync.when(
              data: (liveMessages) {
                final liveIds = liveMessages.map((m) => m.messageId).toSet();
                if (_optimisticMessages.any((opt) => liveIds.contains(opt.messageId))) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted) return;
                    setState(() {
                      _optimisticMessages.removeWhere((opt) => liveIds.contains(opt.messageId));
                    });
                  });
                }

                final messages = [
                  ...liveMessages,
                  ..._optimisticMessages.where((opt) => !liveIds.contains(opt.messageId)),
                ];
                if (messages.length > _previousMessageCount) {
                  WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
                }
                _previousMessageCount = messages.length;

                if (messages.isEmpty) {
                  return Center(
                    child: Text('Say hi 👋', style: AppTextStyles.smMuted),
                  );
                }

                final listItems = _groupMessages(messages);
                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  itemCount: listItems.length,
                  itemBuilder: (context, index) {
                    final item = listItems[index];
                    if (item is DateSeparatorItem) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Center(
                          child: Text(
                            item.dateString,
                            style: AppTextStyles.xsRegular.copyWith(fontSize: 11.5),
                          ),
                        ),
                      );
                    } else if (item is MessageItem) {
                      final msg = item.message;
                      final isMe = msg.senderId == currentUser.uid;
                      return MessageBubble(
                        message: msg,
                        isMe: isMe,
                        themeKey: themeKey,
                        onSwipeToReply: () => setState(() => _replyingToMessage = msg),
                        onPin: () => ref.read(messageRepositoryProvider).pinMessage(widget.chatId, msg),
                        onUnpin: () => ref.read(messageRepositoryProvider).unpinMessage(widget.chatId, msg.messageId),
                        onReactionSelected: (emoji) {
                          ref.read(messageRepositoryProvider).addMessageReaction(
                                chatId: widget.chatId,
                                messageId: msg.messageId,
                                uid: currentUser.uid,
                                emoji: emoji,
                              );
                        },
                        onDelete: () => ref.read(messageRepositoryProvider).deleteMessage(widget.chatId, msg.messageId),
                        onEdit: () {
                          final ctrl = TextEditingController(text: msg.text);
                          showDialog(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              backgroundColor: AppColors.elevatedSurface,
                              title: Text('Edit message', style: AppTextStyles.baseBold),
                              content: TextField(
                                controller: ctrl,
                                style: AppTextStyles.baseRegular,
                                decoration: InputDecoration(
                                  enabledBorder: UnderlineInputBorder(
                                    borderSide: BorderSide(color: AppColors.borderDivider),
                                  ),
                                  focusedBorder: const UnderlineInputBorder(
                                    borderSide: BorderSide(color: AppColors.instagramBlue),
                                  ),
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: Text('Cancel', style: TextStyle(color: AppColors.mutedText)),
                                ),
                                TextButton(
                                  onPressed: () async {
                                    final newText = ctrl.text.trim();
                                    if (newText.isNotEmpty && newText != msg.text) {
                                      await ref.read(messageRepositoryProvider).editMessage(
                                            chatId: widget.chatId,
                                            messageId: msg.messageId,
                                            newText: newText,
                                          );
                                    }
                                    if (ctx.mounted) Navigator.pop(ctx);
                                  },
                                  child: Text('Save', style: TextStyle(color: AppColors.instagramBlue)),
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    }
                    return const SizedBox.shrink();
                  },
                );
              },
              loading: () => Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.mutedText)),
              error: (err, _) => AppErrorWidget(
                message: err.toString(),
                onRetry: () => ref.refresh(chatMessagesProvider(widget.chatId)),
              ),
            ),
          ),
          typingMapAsync.when(
            data: (typingMap) {
              final othersTyping = typingMap.entries.where((e) => e.key != currentUser.uid && e.value).toList();
              if (othersTyping.isEmpty) return const SizedBox.shrink();
              return const Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.only(left: 16, bottom: 8),
                  child: TypingIndicator(),
                ),
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),
          MessageInput(
            chatId: widget.chatId,
            replyText: _replyingToMessage == null
                ? null
                : (_replyingToMessage!.text?.isNotEmpty == true
                    ? _replyingToMessage!.text
                    : '[${_replyingToMessage!.mediaType ?? 'Media'}]'),
            onCancelReply: () => setState(() => _replyingToMessage = null),
            onSendText: _handleSendText,
            onSendMedia: _handleSendMedia,
            onSendMusic: _handleSendMusic,
          ),
        ],
      ),
    );
  }
}
