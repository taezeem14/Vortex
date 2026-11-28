import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../profile/providers/user_providers.dart';
import '../../providers/group_providers.dart';

class CreateGroupScreen extends ConsumerStatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  ConsumerState<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends ConsumerState<CreateGroupScreen> {
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final List<String> _selectedMembers = [];
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _toggleMember(String uid) {
    setState(() {
      if (_selectedMembers.contains(uid)) {
        _selectedMembers.remove(uid);
      } else {
        _selectedMembers.add(uid);
      }
    });
  }

  Future<void> _handleCreateGroup() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      context.showSnackBar('Group name is required.', isError: true);
      return;
    }

    if (_selectedMembers.isEmpty) {
      context.showSnackBar('Please select at least one member.', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final currentUser = ref.read(authStateProvider).value;
      if (currentUser == null) {
        setState(() => _isLoading = false);
        return;
      }

      final group = await ref.read(groupRepositoryProvider).createGroup(
            name: name,
            description: _descController.text.trim(),
            members: _selectedMembers,
            creatorUid: currentUser.uid,
          );

      if (mounted) {
        context.showSnackBar('Group created successfully!');
        context.pushReplacement('/group-chat/${group.groupId}');
      }
    } catch (e) {
      if (mounted) {
        context.showSnackBar('Failed to create group: $e', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(allUsersProvider);
    final currentUser = ref.watch(authStateProvider).value;

    return LoadingOverlay(
      isLoading: _isLoading,
      child: Scaffold(
        backgroundColor: AppColors.primaryBackground,
        appBar: AppBar(
          backgroundColor: AppColors.secondaryBackground,
          leading: IconButton(
            icon: Icon(PhosphorIcons.x(), color: AppColors.secondaryAccent),
            onPressed: () => context.pop(),
          ),
          title: Text('New Group', style: AppTextStyles.mdBold),
          actions: [
            TextButton(
              onPressed: _selectedMembers.isNotEmpty && !_isLoading ? _handleCreateGroup : null,
              child: Text(
                'Create',
                style: AppTextStyles.baseBold.copyWith(
                  color: _selectedMembers.isNotEmpty ? AppColors.primaryAccent : AppColors.mutedText,
                ),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            Container(
              color: AppColors.secondaryBackground,
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  AppTextField(
                    controller: _nameController,
                    labelText: 'Group Name',
                    hintText: 'Enter group subject',
                    prefixIcon: Icon(PhosphorIcons.users(), size: 20),
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: _descController,
                    labelText: 'Description',
                    hintText: 'Group description/rules...',
                    prefixIcon: Icon(PhosphorIcons.note(), size: 20),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'SELECT MEMBERS',
                  style: AppTextStyles.xsBold.copyWith(color: AppColors.primaryAccent),
                ),
              ),
            ),
            const SizedBox(height: 8),

            Expanded(
              child: usersAsync.when(
                data: (users) {
                  final currentUserDoc = ref.watch(currentUserDocProvider).value;
                  final contactUsers = users.where((u) {
                    final isSelf = u.uid == currentUser?.uid;
                    final isFollowed = currentUserDoc?.following.contains(u.uid) == true;
                    final isOwner = u.username.toLowerCase() == 'taezeem';
                    return !isSelf && (isFollowed || isOwner);
                  }).toList();

                  if (contactUsers.isEmpty) {
                    return Center(
                      child: Text(
                        'No contacts available',
                        style: AppTextStyles.smMuted,
                      ),
                    );
                  }

                  return ListView.builder(
                    itemCount: contactUsers.length,
                    itemBuilder: (context, index) {
                      final user = contactUsers[index];
                      final isSelected = _selectedMembers.contains(user.uid);

                      return ListTile(
                        leading: AppAvatar(
                          imageUrl: user.photoURL,
                          isOnline: user.isOnline,
                          showOnlineIndicator: true,
                        ),
                        title: Text(user.displayName, style: AppTextStyles.baseBold),
                        subtitle: Text('@${user.username}', style: AppTextStyles.xsRegular),
                        trailing: Checkbox(
                          value: isSelected,
                          activeColor: AppColors.primaryAccent,
                          checkColor: Colors.white,
                          onChanged: (_) => _toggleMember(user.uid),
                        ),
                        onTap: () => _toggleMember(user.uid),
                      );
                    },
                  );
                },
                loading: () => Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryAccent),
                  ),
                ),
                error: (err, _) => Center(
                  child: Text('Error: $err', style: TextStyle(color: AppColors.destructive)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
