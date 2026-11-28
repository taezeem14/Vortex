import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../music/models/song_model.dart';
import '../../../music/presentation/widgets/music_picker_sheet.dart';
import '../../providers/note_providers.dart';

/// Authentic Instagram Note Composer Screen with centered avatar, floating thought bubble,
/// Sine Music + Synced Lyrics selector, and Close Friends audience toggle.
class CreateNoteScreen extends ConsumerStatefulWidget {
  const CreateNoteScreen({super.key});

  @override
  ConsumerState<CreateNoteScreen> createState() => _CreateNoteScreenState();
}

class _CreateNoteScreenState extends ConsumerState<CreateNoteScreen> {
  final TextEditingController _noteController = TextEditingController();
  SelectedMusicClip? _selectedMusic;
  String _audience = 'followers';
  bool _isSharing = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  bool get _canShare => _noteController.text.trim().isNotEmpty || _selectedMusic != null;

  Future<void> _pickMusic() async {
    final clip = await MusicPickerSheet.show(
      context,
      initialSelection: _selectedMusic,
    );
    if (clip != null && mounted) {
      setState(() => _selectedMusic = clip);
    }
  }

  Future<void> _handleShare() async {
    final currentUser = ref.read(authStateProvider).value;
    if (currentUser == null || !_canShare || _isSharing) return;

    setState(() => _isSharing = true);
    try {
      await ref.read(noteRepositoryProvider).publishNote(
            authorId: currentUser.uid,
            text: _noteController.text.trim(),
            music: _selectedMusic,
            audience: _audience,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Note shared for 24 hours'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to share note: $e'), backgroundColor: AppColors.destructive),
        );
      }
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userDoc = ref.watch(currentUserDocProvider).value;

    return Scaffold(
      backgroundColor: AppColors.primaryBackground,
      appBar: AppBar(
        backgroundColor: AppColors.primaryBackground,
        leading: IconButton(
          icon: Icon(PhosphorIcons.x(), color: AppColors.primaryText, size: 24),
          onPressed: () => context.pop(),
        ),
        title: Text('New note', style: AppTextStyles.mdBold),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: _canShare && !_isSharing ? _handleShare : null,
            child: _isSharing
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.instagramBlue),
                  )
                : Text(
                    'Share',
                    style: AppTextStyles.baseBold.copyWith(
                      color: _canShare ? AppColors.instagramBlue : AppColors.mutedText,
                    ),
                  ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Thought Bubble Input Card
                    Container(
                      constraints: const BoxConstraints(minWidth: 180, maxWidth: 260),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.elevatedSurface,
                        borderRadius: BorderRadius.circular(22),
                        border: _audience == 'close_friends'
                            ? Border.all(color: AppColors.closeFriendsGreen, width: 1.5)
                            : Border.all(color: AppColors.borderDivider, width: 0.7),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_selectedMusic != null) ...[
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: _selectedMusic!.song.artworkUrl.isNotEmpty
                                      ? CachedNetworkImage(
                                          imageUrl: _selectedMusic!.song.artworkUrl,
                                          width: 28,
                                          height: 28,
                                          fit: BoxFit.cover,
                                          errorWidget: (_, _, _) => const Icon(Icons.music_note, size: 20),
                                        )
                                      : const SizedBox(
                                          width: 28,
                                          height: 28,
                                          child: Icon(Icons.music_note, size: 20),
                                        ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _selectedMusic!.song.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.xsBold,
                                      ),
                                      Text(
                                        _selectedMusic!.song.artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.xsRegular.copyWith(fontSize: 10),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                GestureDetector(
                                  onTap: () => setState(() => _selectedMusic = null),
                                  child: Icon(Icons.close, size: 16, color: AppColors.mutedText),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Divider(color: AppColors.borderDivider, height: 1),
                            const SizedBox(height: 4),
                          ],
                          TextField(
                            controller: _noteController,
                            maxLength: 60,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            onChanged: (_) => setState(() {}),
                            style: AppTextStyles.baseRegular,
                            decoration: InputDecoration(
                              hintText: 'Share a thought...',
                              hintStyle: AppTextStyles.baseRegular.copyWith(color: AppColors.mutedText),
                              counterText: '',
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(vertical: 4),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Cloud Connector Circles
                    Padding(
                      padding: const EdgeInsets.only(right: 60),
                      child: Column(
                        children: [
                          Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: AppColors.elevatedSurface,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Padding(
                            padding: const EdgeInsets.only(left: 14),
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: AppColors.elevatedSurface,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    // User Avatar
                    AppAvatar(
                      imageUrl: userDoc?.photoURL ?? '',
                      radius: 48,
                    ),
                    const SizedBox(height: 18),
                    // Add Music Button (Sine Powered)
                    GestureDetector(
                      onTap: _pickMusic,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.elevatedSurface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: AppColors.borderDivider),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              PhosphorIcons.musicNotes(PhosphorIconsStyle.fill),
                              color: _selectedMusic != null
                                  ? AppColors.instagramBlue
                                  : AppColors.primaryText,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _selectedMusic != null ? 'Change music' : 'Add music & lyrics',
                              style: AppTextStyles.smBold,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_selectedMusic?.lyricsSnippet != null &&
                        _selectedMusic!.lyricsSnippet!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        '"${_selectedMusic!.lyricsSnippet!}"',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.xsRegular.copyWith(fontStyle: FontStyle.italic),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          // Bottom Audience Picker Bar
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.borderDivider, width: 0.5)),
              ),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 8,
                children: [
                  _audiencePill(
                    keyVal: 'followers',
                    icon: PhosphorIcons.users(),
                    label: 'Followers you follow back',
                    activeColor: AppColors.instagramBlue,
                  ),
                  _audiencePill(
                    keyVal: 'close_friends',
                    icon: PhosphorIcons.star(PhosphorIconsStyle.fill),
                    label: 'Close Friends',
                    activeColor: AppColors.closeFriendsGreen,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _audiencePill({
    required String keyVal,
    required IconData icon,
    required String label,
    required Color activeColor,
  }) {
    final selected = _audience == keyVal;
    return GestureDetector(
      onTap: () => setState(() => _audience = keyVal),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? activeColor.withValues(alpha: 0.18) : AppColors.elevatedSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? activeColor : AppColors.borderDivider),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: selected ? activeColor : AppColors.mutedText),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTextStyles.xsBold.copyWith(
                color: selected ? activeColor : AppColors.mutedText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
