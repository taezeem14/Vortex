import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/error_widget.dart';
import '../../../../core/widgets/verified_badge.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../providers/user_providers.dart';
import '../../models/user_model.dart';

class AdminPanelScreen extends ConsumerStatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  ConsumerState<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends ConsumerState<AdminPanelScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showManageUserSheet(BuildContext context, UserModel user, bool isOwner) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.elevatedSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return _ManageUserSheet(user: user, isCurrentUserOwner: isOwner);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final allUsersAsync = ref.watch(allUsersProvider);
    final currentUserDoc = ref.watch(currentUserDocProvider).value;
    final isAuthorized = currentUserDoc != null &&
        (currentUserDoc.username.toLowerCase() == 'taezeem' || currentUserDoc.isAdmin);

    if (!isAuthorized) {
      return Scaffold(
        backgroundColor: AppColors.primaryBackground,
        appBar: AppBar(
          backgroundColor: AppColors.secondaryBackground,
          elevation: 0,
          leading: IconButton(
            icon: Icon(PhosphorIcons.caretLeft(), color: AppColors.primaryText),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text('Admin Control Panel', style: AppTextStyles.mdBold),
        ),
        body: Center(
          child: Text('Admin permissions required.', style: AppTextStyles.smMuted),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.primaryBackground,
      appBar: AppBar(
        backgroundColor: AppColors.secondaryBackground,
        elevation: 0,
        leading: IconButton(
          icon: Icon(PhosphorIcons.caretLeft(), color: AppColors.secondaryAccent),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Admin Control Panel',
          style: AppTextStyles.mdBold.copyWith(color: AppColors.secondaryAccent),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              style: AppTextStyles.baseRegular,
              decoration: InputDecoration(
                hintText: 'Search users to manage...',
                hintStyle: AppTextStyles.smMuted,
                prefixIcon: Icon(PhosphorIcons.magnifyingGlass(), color: AppColors.mutedText),
                filled: true,
                fillColor: AppColors.secondaryBackground,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.borderDivider),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.borderDivider),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.primaryAccent),
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onChanged: (val) {
                setState(() {
                  _searchQuery = val.trim().toLowerCase();
                });
              },
            ),
          ),
          Expanded(
            child: allUsersAsync.when(
              data: (users) {
                final manageableUsers = users.where((u) {
                  final matchesSearch = u.displayName.toLowerCase().contains(_searchQuery) ||
                      u.username.toLowerCase().contains(_searchQuery);
                  final isSelf = u.uid == currentUserDoc.uid;
                  final isOwner = u.username.toLowerCase() == 'taezeem';
                  final isTargetAdmin = u.isAdmin;

                  final isCurrentUserOwner = currentUserDoc.username.toLowerCase() == 'taezeem';
                  if (!isCurrentUserOwner && (isTargetAdmin || isOwner)) {
                    return false;
                  }

                  return matchesSearch && !isSelf && !isOwner;
                }).toList();

                if (manageableUsers.isEmpty) {
                  return Center(
                    child: Text(
                      'No manageable users found',
                      style: AppTextStyles.smMuted,
                    ),
                  );
                }

                return ListView.separated(
                  itemCount: manageableUsers.length,
                  separatorBuilder: (context, index) => Divider(color: AppColors.borderDivider, height: 1),
                  itemBuilder: (context, index) {
                    final user = manageableUsers[index];

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      leading: AppAvatar(imageUrl: user.photoURL, radius: 24),
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(
                              user.displayName,
                              style: AppTextStyles.baseBold,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          VerifiedBadge(
                            isVerified: user.isVerified,
                            username: user.username,
                            isAdminUser: user.isAdmin,
                            customBadgeText: user.customBadgeText,
                            customBadgeColor: user.customBadgeColor,
                            customBadgeIcon: user.customBadgeIcon,
                            size: 16,
                          ),
                        ],
                      ),
                      subtitle: Text('@${user.username}', style: AppTextStyles.smMuted),
                      trailing: Icon(
                        PhosphorIcons.gear(),
                        color: AppColors.secondaryAccent,
                      ),
                      onTap: () {
                        final isOwner = currentUserDoc.username.toLowerCase() == 'taezeem';
                        _showManageUserSheet(context, user, isOwner);
                      },
                    );
                  },
                );
              },
              loading: () => Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryAccent),
                ),
              ),
              error: (err, _) => AppErrorWidget(
                message: err.toString(),
                onRetry: () => ref.refresh(allUsersProvider),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ManageUserSheet extends StatefulWidget {
  final UserModel user;
  final bool isCurrentUserOwner;

  const _ManageUserSheet({required this.user, required this.isCurrentUserOwner});

  @override
  State<_ManageUserSheet> createState() => _ManageUserSheetState();
}

class _ManageUserSheetState extends State<_ManageUserSheet> {
  late bool _isVerified;
  late bool _isAdmin;
  late bool _isBanned;
  late TextEditingController _badgeTextController;
  String? _selectedColor;
  String? _selectedIcon;
  bool _isSaving = false;
  String? _errorMessage;

  final List<Map<String, String>> _colorPresets = [
    {'name': 'Gold', 'value': '#FFD700'},
    {'name': 'Purple', 'value': '#8E24AA'},
    {'name': 'Red', 'value': '#E53935'},
    {'name': 'Blue', 'value': '#1E88E5'},
    {'name': 'Green', 'value': '#43A047'},
  ];

  final List<Map<String, dynamic>> _iconPresets = [
    {'name': 'crown', 'icon': Icons.emoji_events},
    {'name': 'star', 'icon': Icons.star},
    {'name': 'shield', 'icon': Icons.shield},
    {'name': 'fire', 'icon': Icons.local_fire_department},
  ];

  @override
  void initState() {
    super.initState();
    _isVerified = widget.user.isVerified;
    _isAdmin = widget.user.isAdmin;
    _isBanned = widget.user.isBanned;
    _badgeTextController = TextEditingController(text: widget.user.customBadgeText ?? '');
    _selectedColor = widget.user.customBadgeColor ?? '#1E88E5';
    _selectedIcon = widget.user.customBadgeIcon;
  }

  @override
  void dispose() {
    _badgeTextController.dispose();
    super.dispose();
  }

  Future<void> _saveChanges() async {
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final badgeText = _badgeTextController.text.trim();

      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.uid)
          .update({
        'isVerified': _isVerified,
        'isAdmin': _isAdmin,
        'isBanned': _isBanned,
        'customBadgeText': badgeText.isNotEmpty ? badgeText : null,
        'customBadgeColor': badgeText.isNotEmpty ? _selectedColor : null,
        'customBadgeIcon': badgeText.isNotEmpty ? _selectedIcon : null,
      });

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('User profile updated successfully.', style: TextStyle(color: Colors.white)),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorMessage = 'Error updating user: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 16,
        right: 16,
        top: 16,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  AppAvatar(imageUrl: widget.user.photoURL, radius: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.user.displayName, style: AppTextStyles.baseBold),
                        Text('@${widget.user.username}', style: AppTextStyles.smMuted),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(height: 24),

              // Switches
              SwitchListTile(
                title: Text('Verified Blue/Green Tick', style: AppTextStyles.baseRegular),
                subtitle: Text('Render verified check next to name', style: AppTextStyles.xsRegular),
                value: _isVerified,
                activeThumbColor: AppColors.primaryAccent,
                onChanged: (val) {
                  setState(() {
                    _isVerified = val;
                  });
                },
              ),
              SwitchListTile(
                title: Text('Promote to Admin', style: AppTextStyles.baseRegular),
                subtitle: Text('Grant full control & admin panel access', style: AppTextStyles.xsRegular),
                value: _isAdmin,
                activeThumbColor: AppColors.primaryAccent,
                onChanged: widget.isCurrentUserOwner ? (val) {
                  setState(() {
                    _isAdmin = val;
                  });
                } : null,
              ),

              const Divider(height: 24),

              // Custom Badge Section
              Text('Custom Pill Badge', style: AppTextStyles.baseBold),
              const SizedBox(height: 12),
              TextField(
                controller: _badgeTextController,
                style: AppTextStyles.baseRegular,
                decoration: InputDecoration(
                  labelText: 'Badge Text (e.g., VIP, Dev)',
                  hintText: 'Leave empty for no custom badge',
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: AppColors.borderDivider),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppColors.instagramBlue),
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),

              if (_badgeTextController.text.trim().isNotEmpty) ...[
                const SizedBox(height: 16),
                Text('Badge Color', style: AppTextStyles.smBold),
                const SizedBox(height: 8),
                Row(
                  children: _colorPresets.map((preset) {
                    final colorVal = preset['value']!;
                    final isSelected = _selectedColor == colorVal;
                    final hex = colorVal.replaceFirst('#', '');
                    final color = Color(int.parse('0xFF$hex'));

                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedColor = colorVal;
                        });
                      },
                      child: Container(
                        margin: const EdgeInsets.only(right: 12),
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: isSelected
                              ? Border.all(color: AppColors.primaryText, width: 2.5)
                              : null,
                        ),
                      ),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 16),
                Text('Badge Icon', style: AppTextStyles.smBold),
                const SizedBox(height: 8),
                Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedIcon = null;
                        });
                      },
                      child: Container(
                        margin: const EdgeInsets.only(right: 12),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: _selectedIcon == null ? AppColors.primaryAccent : AppColors.secondaryBackground,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'None',
                          style: TextStyle(
                            color: _selectedIcon == null ? Colors.white : AppColors.primaryText,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    ..._iconPresets.map((preset) {
                      final name = preset['name'] as String;
                      final icon = preset['icon'] as IconData;
                      final isSelected = _selectedIcon == name;

                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            _selectedIcon = name;
                          });
                        },
                        child: Container(
                          margin: const EdgeInsets.only(right: 12),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isSelected ? AppColors.primaryAccent : AppColors.secondaryBackground,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            icon,
                            size: 16,
                            color: isSelected ? Colors.white : AppColors.primaryText,
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ],

              const Divider(height: 24),

              // Ban Button
              if (widget.isCurrentUserOwner || !widget.user.isAdmin) ...[
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _isBanned ? Colors.green : Colors.red,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: () {
                          setState(() {
                            _isBanned = !_isBanned;
                          });
                        },
                        child: Text(
                          _isBanned ? 'Unban Account' : 'Ban Account',
                          style: AppTextStyles.baseBold.copyWith(color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],

              if (_errorMessage != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.destructive.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: AppTextStyles.xsRegular.copyWith(color: AppColors.destructive),
                  ),
                ),
              ],

              const SizedBox(height: 8),

              // Save / Cancel Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: BorderSide(color: AppColors.borderDivider),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: Text('Cancel', style: AppTextStyles.baseBold.copyWith(color: AppColors.primaryText)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: _isSaving ? null : _saveChanges,
                      child: _isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation(Colors.white)),
                            )
                          : Text('Save Changes', style: AppTextStyles.baseBold.copyWith(color: Colors.white)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
