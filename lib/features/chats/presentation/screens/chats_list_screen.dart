import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/error_widget.dart';
import '../../../../core/widgets/verified_badge.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../notes/presentation/widgets/notes_tray.dart';
import '../../../profile/providers/user_providers.dart';
import '../../providers/chat_providers.dart';
import '../widgets/chat_list_tile.dart';

/// Authentic Instagram Direct Messages Inbox:
/// Header with username ⌄ & Compose icon, Search pill, Instagram Notes Tray with Music & Lyrics,
/// Primary / Groups filter pills, and clean Instagram DM threads.
class ChatsListScreen extends ConsumerStatefulWidget {
  const ChatsListScreen({super.key});

  @override
  ConsumerState<ChatsListScreen> createState() => _ChatsListScreenState();
}

class _ChatsListScreenState extends ConsumerState<ChatsListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedTab = 'primary'; // 'primary' or 'groups'

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showNewMessageSheet(BuildContext outerContext) {
    final router = GoRouter.of(outerContext);
    final chatRepo = ref.read(chatRepositoryProvider);
    showModalBottomSheet(
      context: outerContext,
      isScrollControlled: true,
      backgroundColor: AppColors.secondaryBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.72,
          maxChildSize: 0.92,
          minChildSize: 0.45,
          expand: false,
          builder: (_, scrollCtrl) {
            return Consumer(
              builder: (_, innerRef, _) {
                final currentUser = innerRef.read(authStateProvider).value;
                final currentUserDoc = innerRef.watch(currentUserDocProvider).value;
                final usersAsync = innerRef.watch(allUsersProvider);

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
                      child: Text('New message', style: AppTextStyles.mdBold),
                    ),
                    Divider(color: AppColors.borderDivider, height: 0.5),
                    ListTile(
                      leading: CircleAvatar(
                        radius: 22,
                        backgroundColor: AppColors.elevatedSurface,
                        child: Icon(PhosphorIcons.users(), color: AppColors.primaryText, size: 22),
                      ),
                      title: Text('Create group chat', style: AppTextStyles.smBold),
                      subtitle: Text('Message multiple people at once', style: AppTextStyles.xsRegular),
                      trailing: Icon(PhosphorIcons.caretRight(), size: 16, color: AppColors.mutedText),
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        router.push('/create-group');
                      },
                    ),
                    Divider(color: AppColors.borderDivider, height: 0.5),
                    Expanded(
                      child: usersAsync.when(
                        data: (users) {
                          final filtered = users.where((u) {
                            final isSelf = u.uid == currentUser?.uid;
                            final isFollowed = currentUserDoc?.following.contains(u.uid) == true;
                            final isOwner = u.username.toLowerCase() == 'taezeem';
                            return !isSelf && (isFollowed || isOwner);
                          }).toList();

                          if (filtered.isEmpty) {
                            return Center(
                              child: Text(
                                'Follow people to start messaging them',
                                style: AppTextStyles.smMuted,
                              ),
                            );
                          }

                          return ListView.builder(
                            controller: scrollCtrl,
                            itemCount: filtered.length,
                            itemBuilder: (_, index) {
                              final user = filtered[index];
                              return ListTile(
                                leading: AppAvatar(
                                  imageUrl: user.photoURL,
                                  isOnline: user.isOnline,
                                  showOnlineIndicator: true,
                                  radius: 22,
                                ),
                                title: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        user.displayName,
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
                                subtitle: Text('@${user.username}', style: AppTextStyles.xsRegular),
                                onTap: () async {
                                  Navigator.pop(sheetCtx);
                                  if (currentUser == null) return;
                                  try {
                                    final chat = await chatRepo.createDirectChat(currentUser.uid, user.uid);
                                    if (mounted) {
                                      router.push('/chat/${chat.chatId}');
                                    }
                                  } catch (e) {
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('Could not open chat: $e'),
                                          backgroundColor: AppColors.destructive,
                                        ),
                                      );
                                    }
                                  }
                                },
                              );
                            },
                          );
                        },
                        loading: () => Center(
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.mutedText),
                        ),
                        error: (err, _) => Center(child: Text('Error: $err')),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUserDoc = ref.watch(currentUserDocProvider).value;
    final chatsAsync = ref.watch(userChatsProvider);

    return Scaffold(
      backgroundColor: AppColors.primaryBackground,
      appBar: AppBar(
        backgroundColor: AppColors.primaryBackground,
        elevation: 0,
        titleSpacing: 16,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              currentUserDoc?.username ?? 'Messages',
              style: AppTextStyles.lgBold,
            ),
            if (currentUserDoc != null)
              VerifiedBadge(
                isVerified: currentUserDoc.isVerified,
                username: currentUserDoc.username,
                size: 15,
              ),
            const SizedBox(width: 4),
            Icon(PhosphorIcons.caretDown(PhosphorIconsStyle.bold), size: 13, color: AppColors.primaryText),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(PhosphorIcons.musicNotesPlus(), color: AppColors.primaryText, size: 24),
            tooltip: 'New Note with Music',
            onPressed: () => context.push('/create-note'),
          ),
          IconButton(
            icon: Icon(PhosphorIcons.notePencil(), color: AppColors.primaryText, size: 24),
            tooltip: 'New Message',
            onPressed: () => _showNewMessageSheet(context),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          // Instagram Search Bar
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Container(
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.elevatedSurface,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
                  style: AppTextStyles.smRegular,
                  decoration: InputDecoration(
                    hintText: 'Search',
                    hintStyle: AppTextStyles.smMuted,
                    prefixIcon: Icon(PhosphorIcons.magnifyingGlass(), size: 18, color: AppColors.mutedText),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: Icon(Icons.close, size: 16, color: AppColors.mutedText),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 9),
                  ),
                ),
              ),
            ),
          ),

          // Authentic Instagram Notes Tray (with Sine Music + Lyrics!)
          const SliverToBoxAdapter(
            child: NotesTray(),
          ),

          // Primary / Groups Section Header
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  _filterTabPill('Messages', 'primary'),
                  const SizedBox(width: 8),
                  _filterTabPill('Groups', 'groups'),
                ],
              ),
            ),
          ),

          // Conversations List
          chatsAsync.when(
            data: (allChats) {
              final chats = allChats.where((chat) {
                if (_selectedTab == 'groups' && chat.type != 'group') return false;
                if (_selectedTab == 'primary' && chat.type == 'group') return false;
                if (_searchQuery.isNotEmpty) {
                  final textMatch =
                      chat.lastMessage?.text.toLowerCase().contains(_searchQuery) ?? false;
                  return textMatch || _searchQuery.isEmpty;
                }
                return true;
              }).toList();

              if (chats.isEmpty) {
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(PhosphorIcons.paperPlaneTilt(), size: 46, color: AppColors.mutedText),
                        const SizedBox(height: 12),
                        Text(
                          _selectedTab == 'groups' ? 'No group chats yet' : 'Your messages',
                          style: AppTextStyles.baseBold,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Send private photos, songs, and messages.',
                          style: AppTextStyles.smMuted,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () => _showNewMessageSheet(context),
                          child: const Text('Send message'),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => ChatListTile(chat: chats[index]),
                  childCount: chats.length,
                ),
              );
            },
            loading: () => SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.mutedText),
              ),
            ),
            error: (err, _) => SliverFillRemaining(
              hasScrollBody: false,
              child: AppErrorWidget(
                message: err.toString(),
                onRetry: () => ref.refresh(userChatsProvider),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterTabPill(String label, String key) {
    final selected = _selectedTab == key;
    return GestureDetector(
      onTap: () => setState(() => _selectedTab = key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryText : AppColors.elevatedSurface,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: AppTextStyles.xsBold.copyWith(
            color: selected ? AppColors.primaryBackground : AppColors.primaryText,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
