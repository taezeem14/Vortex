import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../app/theme/theme_provider.dart';
import '../../../auth/providers/auth_providers.dart';
import 'admin_panel_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final currentUserDoc = ref.watch(currentUserDocProvider).value;
    final isAdmin = currentUserDoc != null &&
        (currentUserDoc.username.toLowerCase() == 'taezeem' || currentUserDoc.isAdmin);

    return Scaffold(
      backgroundColor: AppColors.primaryBackground,
      appBar: AppBar(
        backgroundColor: AppColors.primaryBackground,
        elevation: 0,
        leading: IconButton(
          icon: Icon(PhosphorIcons.caretLeft(), color: AppColors.primaryText),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Settings and activity', style: AppTextStyles.mdBold),
      ),
      body: ListView(
        children: [
          _sectionHeader('Appearance'),
          ListTile(
            leading: Icon(
              themeMode == ThemeMode.dark ? PhosphorIcons.moon() : PhosphorIcons.sun(),
              color: AppColors.primaryText,
            ),
            title: Text('Dark mode', style: AppTextStyles.baseRegular),
            trailing: Switch(
              value: themeMode == ThemeMode.dark,
              activeThumbColor: AppColors.instagramBlue,
              onChanged: (_) => ref.read(themeModeProvider.notifier).toggleTheme(),
            ),
          ),
          Divider(color: AppColors.borderDivider, height: 0.5),
          _sectionHeader('How you use Vortex'),
          ListTile(
            leading: Icon(PhosphorIcons.bell(), color: AppColors.primaryText),
            title: Text('Notifications', style: AppTextStyles.baseRegular),
            trailing: Icon(PhosphorIcons.caretRight(), size: 16, color: AppColors.mutedText),
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Push & in-app notifications are enabled.')),
            ),
          ),
          ListTile(
            leading: Icon(PhosphorIcons.lockKey(), color: AppColors.primaryText),
            title: Text('Account privacy', style: AppTextStyles.baseRegular),
            trailing: Icon(PhosphorIcons.caretRight(), size: 16, color: AppColors.mutedText),
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Privacy & security rules are active.')),
            ),
          ),
          if (isAdmin) ...[
            Divider(color: AppColors.borderDivider, height: 0.5),
            _sectionHeader('Administrator'),
            ListTile(
              leading: const Icon(Icons.shield, color: AppColors.instagramBlue),
              title: Text('Admin Control Panel',
                  style: AppTextStyles.baseBold.copyWith(color: AppColors.instagramBlue)),
              subtitle: Text('Verify accounts, custom badges & moderation', style: AppTextStyles.xsRegular),
              trailing: Icon(PhosphorIcons.caretRight(), size: 16, color: AppColors.instagramBlue),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AdminPanelScreen()),
              ),
            ),
          ],
          Divider(color: AppColors.borderDivider, height: 0.5),
          _sectionHeader('More info & author'),
          ListTile(
            leading: Icon(PhosphorIcons.code(), color: AppColors.primaryText),
            title: Text('Created by Muhammad Taezeem Tariq', style: AppTextStyles.baseRegular),
            subtitle: Text('@taezeem14 • Vortex & Sine', style: AppTextStyles.xsRegular),
            trailing: Icon(PhosphorIcons.arrowSquareOut(), size: 16, color: AppColors.mutedText),
            onTap: () => launchUrl(
              Uri.parse('https://github.com/taezeem14/Vortex'),
              mode: LaunchMode.externalApplication,
            ),
          ),
          ListTile(
            leading: Icon(PhosphorIcons.musicNotes(), color: AppColors.primaryText),
            title: Text('Powered by Sine Music Engine', style: AppTextStyles.baseRegular),
            subtitle: Text('github.com/taezeem14/Sine • GPL-3.0', style: AppTextStyles.xsRegular),
            trailing: Icon(PhosphorIcons.arrowSquareOut(), size: 16, color: AppColors.mutedText),
            onTap: () => launchUrl(
              Uri.parse('https://github.com/taezeem14/Sine'),
              mode: LaunchMode.externalApplication,
            ),
          ),
          ListTile(
            leading: Icon(PhosphorIcons.heart(), color: AppColors.instagramLikeRed),
            title: Text('Support the creator (UPI)', style: AppTextStyles.baseRegular),
            subtitle: Text('7006616470@fam • Tap to copy', style: AppTextStyles.xsRegular),
            trailing: Icon(PhosphorIcons.copy(), size: 16, color: AppColors.mutedText),
            onTap: () async {
              await Clipboard.setData(const ClipboardData(text: '7006616470@fam'));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('UPI ID copied: 7006616470@fam')),
                );
              }
            },
          ),
          Divider(color: AppColors.borderDivider, height: 0.5),
          _sectionHeader('Login'),
          ListTile(
            leading: Icon(PhosphorIcons.signOut(), color: AppColors.destructive),
            title: Text(
              'Log out @${currentUserDoc?.username ?? ''}',
              style: AppTextStyles.baseBold.copyWith(color: AppColors.destructive),
            ),
            onTap: () async {
              await ref.read(authRepositoryProvider).signOut();
              if (context.mounted) Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
      child: Text(title, style: AppTextStyles.xsBold.copyWith(color: AppColors.mutedText)),
    );
  }
}
