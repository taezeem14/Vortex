import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../music/models/song_model.dart';
import '../../../music/presentation/widgets/music_picker_sheet.dart';
import '../../providers/feed_provider.dart';
import '../../providers/feed_providers.dart';

/// Authentic Instagram New Post Screen with carousel photo picker, Sine Music picker,
/// Location, Hide Like Count toggle, and Turn Off Commenting toggle.
class CreatePostScreen extends ConsumerStatefulWidget {
  const CreatePostScreen({super.key});

  @override
  ConsumerState<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends ConsumerState<CreatePostScreen> {
  final List<File> _selectedFiles = [];
  final _captionController = TextEditingController();
  final _locationController = TextEditingController();
  final _picker = ImagePicker();

  SelectedMusicClip? _selectedMusic;
  bool _hideLikeCount = false;
  bool _commentsDisabled = false;
  bool _isLoading = false;

  @override
  void dispose() {
    _captionController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    if (_selectedFiles.length >= 10) {
      context.showSnackBar('You can select up to 10 photos.', isError: true);
      return;
    }
    try {
      final pickedFiles = await _picker.pickMultiImage(
        imageQuality: 50,
        maxWidth: 1080,
        maxHeight: 1080,
      );
      if (pickedFiles.isNotEmpty && mounted) {
        setState(() {
          final spaceLeft = 10 - _selectedFiles.length;
          _selectedFiles.addAll(pickedFiles.take(spaceLeft).map((x) => File(x.path)));
        });
      }
    } catch (e) {
      debugPrint('Error picking images: $e');
      if (mounted) {
        context.showSnackBar('Could not select photos: $e', isError: true);
      }
    }
  }

  Future<void> _pickMusic() async {
    final clip = await MusicPickerSheet.show(context, initialSelection: _selectedMusic);
    if (clip != null && mounted) {
      setState(() => _selectedMusic = clip);
    }
  }

  Future<void> _handlePublish() async {
    if (_selectedFiles.isEmpty) {
      context.showSnackBar('Please select at least one photo.', isError: true);
      return;
    }

    setState(() => _isLoading = true);
    try {
      final currentUser = ref.read(authStateProvider).value;
      if (currentUser == null) return;

      final caption = _captionController.text.trim();
      final location = _locationController.text.trim();
      final tags = Formatters.extractHashtags(caption);

      await ref.read(postRepositoryProvider).createPost(
            authorId: currentUser.uid,
            caption: caption,
            mediaFiles: _selectedFiles,
            mediaType: _selectedFiles.length > 1 ? 'carousel' : 'image',
            location: location.isNotEmpty ? location : null,
            tags: tags,
            music: _selectedMusic,
            hideLikeCount: _hideLikeCount,
            commentsDisabled: _commentsDisabled,
          );

      ref.read(recommendedFeedStateProvider.notifier).fetchInitial(force: true);
      if (mounted) {
        context.showSnackBar('Shared to Feed!');
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        context.showSnackBar('Failed to share post: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LoadingOverlay(
      isLoading: _isLoading,
      child: Scaffold(
        backgroundColor: AppColors.primaryBackground,
        appBar: AppBar(
          backgroundColor: AppColors.primaryBackground,
          leading: IconButton(
            icon: Icon(PhosphorIcons.x(), color: AppColors.primaryText),
            onPressed: () => context.pop(),
          ),
          title: Text('New post', style: AppTextStyles.mdBold),
          actions: [
            TextButton(
              onPressed: _isLoading ? null : _handlePublish,
              child: Text(
                'Share',
                style: AppTextStyles.baseBold.copyWith(
                  color: _selectedFiles.isNotEmpty ? AppColors.instagramBlue : AppColors.mutedText,
                ),
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            // Media Carousel / Picker
            Padding(
              padding: const EdgeInsets.all(16),
              child: _selectedFiles.isNotEmpty
                  ? SizedBox(
                      height: 120,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: _selectedFiles.length + (_selectedFiles.length < 10 ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == _selectedFiles.length) {
                            return GestureDetector(
                              onTap: _pickImages,
                              child: Container(
                                width: 110,
                                margin: const EdgeInsets.only(right: 8),
                                decoration: BoxDecoration(
                                  color: AppColors.elevatedSurface,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(PhosphorIcons.plus(), color: AppColors.mutedText, size: 28),
                              ),
                            );
                          }
                          return Stack(
                            children: [
                              Container(
                                width: 110,
                                margin: const EdgeInsets.only(right: 8),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  image: DecorationImage(
                                    image: FileImage(_selectedFiles[index]),
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              Positioned(
                                right: 12,
                                top: 4,
                                child: GestureDetector(
                                  onTap: () => setState(() => _selectedFiles.removeAt(index)),
                                  child: const CircleAvatar(
                                    radius: 10,
                                    backgroundColor: Colors.black54,
                                    child: Icon(Icons.close, size: 12, color: Colors.white),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    )
                  : GestureDetector(
                      onTap: _pickImages,
                      child: Container(
                        height: 220,
                        decoration: BoxDecoration(
                          color: AppColors.secondaryBackground,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.borderDivider),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(PhosphorIcons.images(), size: 46, color: AppColors.mutedText),
                            const SizedBox(height: 10),
                            Text('Select photos (up to 10)', style: AppTextStyles.smMuted),
                          ],
                        ),
                      ),
                    ),
            ),

            // Caption Input
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _captionController,
                maxLines: 4,
                minLines: 2,
                style: AppTextStyles.baseRegular,
                decoration: InputDecoration(
                  hintText: 'Write a caption...',
                  hintStyle: AppTextStyles.smMuted,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
            Divider(color: AppColors.borderDivider, height: 1),

            // Add Music Row (Sine Powered)
            ListTile(
              leading: _selectedMusic != null && _selectedMusic!.song.artworkUrl.isNotEmpty
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: CachedNetworkImage(
                        imageUrl: _selectedMusic!.song.artworkUrl,
                        width: 34,
                        height: 34,
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) => Icon(PhosphorIcons.musicNotes(), color: AppColors.primaryText),
                      ),
                    )
                  : Icon(PhosphorIcons.musicNotes(), color: AppColors.primaryText),
              title: Text(
                _selectedMusic != null ? _selectedMusic!.song.title : 'Add music',
                style: AppTextStyles.baseRegular,
              ),
              subtitle: _selectedMusic != null
                  ? Text(_selectedMusic!.song.artist, style: AppTextStyles.xsRegular)
                  : null,
              trailing: _selectedMusic != null
                  ? IconButton(
                      icon: Icon(Icons.close, size: 18, color: AppColors.mutedText),
                      onPressed: () => setState(() => _selectedMusic = null),
                    )
                  : Icon(PhosphorIcons.caretRight(), size: 18, color: AppColors.mutedText),
              onTap: _pickMusic,
            ),
            Divider(color: AppColors.borderDivider, height: 1),

            // Add Location Row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  Icon(PhosphorIcons.mapPin(), color: AppColors.primaryText, size: 22),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      controller: _locationController,
                      style: AppTextStyles.baseRegular,
                      decoration: InputDecoration(
                        hintText: 'Add location',
                        hintStyle: AppTextStyles.smMuted,
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Divider(color: AppColors.borderDivider, height: 1),

            // Advanced Instagram Toggles
            SwitchListTile(
              value: _hideLikeCount,
              onChanged: (v) => setState(() => _hideLikeCount = v),
              activeThumbColor: AppColors.instagramBlue,
              title: Text('Hide like count on this post', style: AppTextStyles.smRegular),
            ),
            SwitchListTile(
              value: _commentsDisabled,
              onChanged: (v) => setState(() => _commentsDisabled = v),
              activeThumbColor: AppColors.instagramBlue,
              title: Text('Turn off commenting', style: AppTextStyles.smRegular),
            ),
          ],
        ),
      ),
    );
  }
}
