import 'package:flutter/material.dart';
import '../../../../core/utils/image_utils.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../profile/providers/user_providers.dart';
import '../../models/group_model.dart';
import '../../providers/group_providers.dart';

class GroupInfoSheet extends ConsumerWidget {
  final String groupId;

  const GroupInfoSheet({
    super.key,
    required this.groupId,
  });

  void _copyInviteLink(BuildContext context, String hash) {
    final link = 'https://vortex.app/join/$hash';
    Clipboard.setData(ClipboardData(text: link));
    context.showSnackBar('Invite link copied to clipboard!');
  }

  void _showMemberActions(BuildContext context, WidgetRef ref, GroupModel group, String memberUid, String currentUid) {
    final isAdmin = group.admins.contains(currentUid);
    if (!isAdmin || memberUid == currentUid) return;

    final isTargetAdmin = group.admins.contains(memberUid);

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: AppColors.elevatedSurface,
          title: Text('Manage Member', style: AppTextStyles.mdBold),
          content: Text('Perform admin actions on this user.', style: AppTextStyles.smRegular),
          actions: [
            TextButton(
              onPressed: () async {
                Navigator.pop(dialogCtx);
                try {
                  await ref.read(groupRepositoryProvider).toggleAdminStatus(
                        group.groupId,
                        memberUid,
                        !isTargetAdmin,
                      );
                } catch (e) {
                  if (context.mounted) {
                    context.showSnackBar('Failed to update admin status: $e', isError: true);
                  }
                }
              },
              child: Text(isTargetAdmin ? 'Dismiss as Admin' : 'Make Group Admin'),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(dialogCtx);
                try {
                  await ref.read(groupRepositoryProvider).removeMember(group.groupId, memberUid);
                } catch (e) {
                  if (context.mounted) {
                    context.showSnackBar('Failed to remove member: $e', isError: true);
                  }
                }
              },
              child: Text('Remove from Group', style: TextStyle(color: AppColors.destructive)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );
  }

  Widget _fallbackScaffold(BuildContext context, Widget body) {
    return Scaffold(
      backgroundColor: AppColors.primaryBackground,
      appBar: AppBar(
        backgroundColor: AppColors.secondaryBackground,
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
        title: Text('Group Info', style: AppTextStyles.mdBold),
      ),
      body: body,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groupAsync = ref.watch(groupDetailsProvider(groupId));
    final currentUser = ref.watch(authStateProvider).value;
    if (currentUser == null) {
      return _fallbackScaffold(context, Center(child: Text('Not signed in', style: AppTextStyles.smMuted)));
    }

    return groupAsync.when(
      data: (group) {
        if (group == null) {
          return _fallbackScaffold(context, Center(child: Text('Group not found', style: AppTextStyles.smMuted)));
        }

        final isAdmin = group.admins.contains(currentUser.uid);

        return Scaffold(
          backgroundColor: AppColors.primaryBackground,
          appBar: AppBar(
            backgroundColor: AppColors.secondaryBackground,
            title: Text(group.name, style: AppTextStyles.mdBold),
            centerTitle: true,
          ),
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  color: AppColors.secondaryBackground,
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 40,
                        backgroundColor: AppColors.elevatedSurface,
                        backgroundImage: group.photoURL != null ? ImageUtils.getUniversalImageProvider(group.photoURL!) : null,
                        child: group.photoURL == null
                            ? Icon(PhosphorIcons.users(), size: 40, color: AppColors.primaryAccent)
                            : null,
                      ),
                      const SizedBox(height: 12),
                      Text(group.name, style: AppTextStyles.lgBold),
                      const SizedBox(height: 4),
                      Text(
                        group.description.isNotEmpty ? group.description : 'No description provided',
                        style: AppTextStyles.smMuted,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Text('INVITE LINK', style: AppTextStyles.xsBold.copyWith(color: AppColors.primaryAccent)),
                ),
                const SizedBox(height: 8),
                ListTile(
                  tileColor: AppColors.secondaryBackground,
                  leading: Icon(PhosphorIcons.link(), color: AppColors.secondaryAccent),
                  title: Text(
                    'vortex.app/join/${group.inviteLink}',
                    style: AppTextStyles.smRegular,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: IconButton(
                    icon: Icon(PhosphorIcons.copy(), color: AppColors.primaryAccent),
                    onPressed: () => _copyInviteLink(context, group.inviteLink),
                  ),
                ),
                const SizedBox(height: 24),

                if (isAdmin) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Text('GROUP SETTINGS', style: AppTextStyles.xsBold.copyWith(color: AppColors.primaryAccent)),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    tileColor: AppColors.secondaryBackground,
                    title: Text('Only Admins Can Message', style: AppTextStyles.smRegular),
                    value: group.settings.onlyAdminsCanMessage,
                    activeThumbColor: AppColors.primaryAccent,
                    onChanged: (val) {
                      ref.read(groupRepositoryProvider).updateGroupSettings(
                            group.groupId,
                            group.settings.copyWith(onlyAdminsCanMessage: val),
                          );
                    },
                  ),
                  SwitchListTile(
                    tileColor: AppColors.secondaryBackground,
                    title: Text('Only Admins Can Edit Info', style: AppTextStyles.smRegular),
                    value: group.settings.onlyAdminsCanEditInfo,
                    activeThumbColor: AppColors.primaryAccent,
                    onChanged: (val) {
                      ref.read(groupRepositoryProvider).updateGroupSettings(
                            group.groupId,
                            group.settings.copyWith(onlyAdminsCanEditInfo: val),
                          );
                    },
                  ),
                  const SizedBox(height: 24),
                ],

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Text(
                    'MEMBERS (${group.members.length})',
                    style: AppTextStyles.xsBold.copyWith(color: AppColors.primaryAccent),
                  ),
                ),
                const SizedBox(height: 8),
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: group.members.length,
                  itemBuilder: (context, index) {
                    final memberUid = group.members[index];
                    final memberAsync = ref.watch(userProfileStreamProvider(memberUid));
                    final isMemberAdmin = group.admins.contains(memberUid);

                    return memberAsync.when(
                      data: (user) {
                        if (user == null) return const SizedBox.shrink();
                        return ListTile(
                          tileColor: AppColors.secondaryBackground,
                          onLongPress: () => _showMemberActions(context, ref, group, memberUid, currentUser.uid),
                          leading: AppAvatar(imageUrl: user.photoURL, isOnline: user.isOnline, showOnlineIndicator: true),
                          title: Text(user.displayName, style: AppTextStyles.baseBold),
                          subtitle: Text('@${user.username}', style: AppTextStyles.xsRegular),
                          trailing: isMemberAdmin
                              ? Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: AppColors.primaryAccent),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    'Admin',
                                    style: AppTextStyles.xsBold.copyWith(color: AppColors.primaryAccent),
                                  ),
                                )
                              : null,
                        );
                      },
                      loading: () => const ListTile(title: Text('Loading...')),
                      error: (_, _) => const SizedBox.shrink(),
                    );
                  },
                ),
                const SizedBox(height: 32),

                ListTile(
                  tileColor: AppColors.secondaryBackground,
                  leading: Icon(Icons.exit_to_app, color: AppColors.destructive),
                  title: Text('Leave Group', style: TextStyle(color: AppColors.destructive, fontWeight: FontWeight.bold)),
                  onTap: () async {
                    try {
                      await ref.read(groupRepositoryProvider).removeMember(group.groupId, currentUser.uid);
                      if (context.mounted) {
                        context.go('/chats');
                      }
                    } catch (e) {
                      if (context.mounted) {
                        context.showSnackBar('Could not leave group: $e', isError: true);
                      }
                    }
                  },
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        );
      },
      loading: () => _fallbackScaffold(context, const Center(child: CircularProgressIndicator())),
      error: (err, _) => _fallbackScaffold(context, Center(child: Text('Error: $err', style: AppTextStyles.smMuted))),
    );
  }
}
