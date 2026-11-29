import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/error_widget.dart';
import '../../../../core/widgets/verified_badge.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../notes/presentation/widgets/notes_tray.dart';
import '../../../profile/models/user_model.dart';
import '../../../profile/providers/user_providers.dart';
import '../../providers/chat_providers.dart';
import '../widgets/chat_list_tile.dart';

/// Authentic Instagram Direct Messages Inbox:
/// Back arrow to Feed + flexible username ⌄ + Compose icon, clean Search bar,
/// Instagram Notes Tray with Sine Music & Lyrics, Messages / Groups pills, and DM threads.
class ChatsListScreen extends ConsumerStatefulWidget {
  const ChatsListScreen({super.key});

  @override
  ConsumerState<ChatsListScreen> createState() => _ChatsListScreenState();
}

class _ChatsListScreenState extends ConsumerState<ChatsListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedTab = 'primary';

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
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.borderDivider,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text('New message', style: AppTextStyles.baseBold.copyWith(fontSize: 16)),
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
                          final others = users
                              .where((u) =>
                                  u.uid != currentUser?.uid &&
                                  u.username.toLowerCase() != 'memebot')
                              .toList();
                          others.sort((a, b) {
                            final aFol = currentUserDoc?.following.contains(a.uid) == true ? 0 : 1;
                            final bFol = currentUserDoc?.following.contains(b.uid) == true ? 0 : 1;
                            return aFol.compareTo(bFol);
                          });

                          if (others.isEmpty) {
                            return Center(
                              child: Text('No accounts found yet', style: AppTextStyles.smMuted),
                            );
                          }

                          return ListView.builder(
                            controller: scrollCtrl,
                            itemCount: others.length,
                            itemBuilder: (_, index) {
                              final user = others[index];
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
                                        user.displayName.isNotEmpty ? user.displayName : user.username,
                                        style: AppTextStyles.smBold,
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
    final isWeb = context.isWeb;
    final currentUserDoc = ref.watch(currentUserDocProvider).value;
    final currentUid = currentUserDoc?.uid ?? ref.watch(authStateProvider).value?.uid ?? '';
    final chatsAsync = ref.watch(userChatsProvider);
    final allUsers = ref.watch(allUsersProvider).value ?? const <UserModel>[];
    final usersById = {for (final u in allUsers) u.uid: u};

    return Scaffold(
      backgroundColor: AppColors.primaryBackground,
      appBar: AppBar(
        backgroundColor: AppColors.primaryBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: !isWeb
            ? IconButton(
                icon: Icon(PhosphorIcons.arrowLeft(), color: AppColors.primaryText, size: 24),
                onPressed: () => context.go('/feed'),
                tooltip: 'Back to Feed',
              )
            : null,
        titleSpacing: isWeb ? 16 : 0,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                currentUserDoc?.username ?? 'Messages',
                style: AppTextStyles.lgBold.copyWith(fontSize: 20),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (currentUserDoc != null)
              VerifiedBadge(
                isVerified: currentUserDoc.isVerified,
                username: currentUserDoc.username,
                isAdminUser: currentUserDoc.isAdmin,
                size: 14,
              ),
            const SizedBox(width: 4),
            Icon(PhosphorIcons.caretDown(PhosphorIconsStyle.bold), size: 12, color: AppColors.primaryText),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(PhosphorIcons.notePencil(), color: AppColors.primaryText, size: 24),
            tooltip: 'New message',
            onPressed: () => _showNewMessageSheet(context),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          // Clean Instagram Rounded Search Pill
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Container(
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.elevatedSurface,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
                  style: AppTextStyles.smRegular.copyWith(fontSize: 14),
                  textAlignVertical: TextAlignVertical.center,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Search',
                    hintStyle: AppTextStyles.smMuted.copyWith(fontSize: 14),
                    prefixIcon: Icon(PhosphorIcons.magnifyingGlass(), size: 18, color: AppColors.mutedText),
                    prefixIconConstraints: const BoxConstraints(minWidth: 38, minHeight: 36),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? GestureDetector(
                            onTap: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                            child: Icon(Icons.cancel, size: 16, color: AppColors.mutedText),
                          )
                        : null,
                    suffixIconConstraints: const BoxConstraints(minWidth: 34, minHeight: 36),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
            ),
          ),

          // Authentic Instagram Notes Tray (with Sine Music + Lyrics!)
          const SliverToBoxAdapter(
            child: NotesTray(),
          ),

          // Messages / Groups Section Header
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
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
                  final otherUid = chat.participants.firstWhere(
                    (id) => id != currentUid,
                    orElse: () => '',
                  );
                  final otherUser = usersById[otherUid];
                  final userMatch = otherUser != null &&
                      (otherUser.username.toLowerCase().contains(_searchQuery) ||
                          otherUser.displayName.toLowerCase().contains(_searchQuery));
                  return textMatch || userMatch;
                }
                return true;
              }).toList();

              if (chats.isEmpty) {
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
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
                            'Send private photos, songs, and messages to a friend.',
                            textAlign: TextAlign.center,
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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6.5),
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
