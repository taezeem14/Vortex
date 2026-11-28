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
import '../../../../core/widgets/loading_overlay.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../music/models/song_model.dart';
import '../../../music/presentation/widgets/music_picker_sheet.dart';
import '../../providers/status_providers.dart';

/// Authentic Instagram Story Creator:
/// Photo or Create Text Mode, gradient backgrounds, Sine Music + Lyrics Sticker,
/// and Your Story / Close Friends share pills!
class CreateStatusScreen extends ConsumerStatefulWidget {
  const CreateStatusScreen({super.key});

  @override
  ConsumerState<CreateStatusScreen> createState() => _CreateStatusScreenState();
}

class _CreateStatusScreenState extends ConsumerState<CreateStatusScreen> {
  final _picker = ImagePicker();
  File? _selectedImage;
  final _textController = TextEditingController();
  final _captionController = TextEditingController();

  bool _isTextStory = true;
  bool _isLoading = false;
  int _colorIndex = 0;
  SelectedMusicClip? _selectedMusic;

  static const List<List<Color>> _igGradients = [
    [Color(0xFF833AB4), Color(0xFFFD1D1D), Color(0xFFFCB045)],
    [Color(0xFF0095F6), Color(0xFF6C5CE7)],
    [Color(0xFF141E30), Color(0xFF243B55)],
    [Color(0xFFFF416C), Color(0xFFFF4B2B)],
    [Color(0xFF11998E), Color(0xFF38EF7D)],
    [Color(0xFF1A1A1A), Color(0xFF000000)],
  ];

  static const List<String> _bgColorHexes = [
    '#833AB4',
    '#0095F6',
    '#141E30',
    '#FF416C',
    '#11998E',
    '#121212',
  ];

  @override
  void dispose() {
    _textController.dispose();
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final pickedFile = await _picker.pickImage(
        source: source,
        imageQuality: 50,
        maxWidth: 1080,
        maxHeight: 1920,
      );
      if (pickedFile != null && mounted) {
        setState(() {
          _selectedImage = File(pickedFile.path);
          _isTextStory = false;
        });
      }
    } catch (e) {
      debugPrint('Error picking story image: $e');
      if (mounted) {
        context.showSnackBar('Could not select photo: $e', isError: true);
      }
    }
  }

  Future<void> _pickMusic() async {
    final clip = await MusicPickerSheet.show(context, initialSelection: _selectedMusic);
    if (clip != null && mounted) {
      setState(() => _selectedMusic = clip);
    }
  }

  Future<void> _handlePublish({required bool closeFriends}) async {
    final currentUser = ref.read(authStateProvider).value;
    if (currentUser == null) return;

    if (_isTextStory && _textController.text.trim().isEmpty && _selectedMusic == null) {
      context.showSnackBar('Write something, add music, or select a photo.', isError: true);
      return;
    }

    setState(() => _isLoading = true);
    try {
      await ref.read(statusRepositoryProvider).createStatus(
            authorId: currentUser.uid,
            mediaFile: _isTextStory ? null : _selectedImage,
            mediaType: _isTextStory ? 'text' : 'image',
            caption: _isTextStory ? _textController.text.trim() : _captionController.text.trim(),
            backgroundColor: _isTextStory ? _bgColorHexes[_colorIndex] : null,
            isCloseFriends: closeFriends,
            music: _selectedMusic,
          );

      if (mounted) {
        context.showSnackBar(
          closeFriends ? 'Shared to Close Friends!' : 'Added to your story!',
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        context.showSnackBar('Failed to share story: $e', isError: true);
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
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            // Full-Screen Story Canvas
            Positioned.fill(
              child: _isTextStory
                  ? Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: _igGradients[_colorIndex],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Center(
                        child: SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(
                            28,
                            MediaQuery.of(context).padding.top + 64,
                            28,
                            MediaQuery.of(context).viewInsets.bottom + 90,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_selectedMusic != null) _buildMusicStickerPreview(),
                              TextField(
                                controller: _textController,
                                maxLines: null,
                                keyboardType: TextInputType.multiline,
                                style: const TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                                textAlign: TextAlign.center,
                                decoration: const InputDecoration(
                                  hintText: 'Tap to type...',
                                  hintStyle: TextStyle(color: Colors.white54),
                                  filled: false,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        if (_selectedImage != null)
                          Image.file(_selectedImage!, fit: BoxFit.cover),
                        if (_selectedMusic != null)
                          Center(child: _buildMusicStickerPreview()),
                      ],
                    ),
            ),

            // Top Instagram Story Toolbar
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              left: 12,
              right: 12,
              child: Row(
                children: [
                  _circleToolBtn(
                    icon: PhosphorIcons.x(),
                    onTap: () => context.pop(),
                  ),
                  const Spacer(),
                  if (_isTextStory) ...[
                    _circleToolBtn(
                      icon: PhosphorIcons.palette(),
                      onTap: () => setState(() => _colorIndex = (_colorIndex + 1) % _igGradients.length),
                    ),
                    const SizedBox(width: 8),
                  ] else ...[
                    _circleToolBtn(
                      icon: PhosphorIcons.textAa(),
                      onTap: () => setState(() {
                        _isTextStory = true;
                        _selectedImage = null;
                      }),
                    ),
                    const SizedBox(width: 8),
                  ],
                  _circleToolBtn(
                    icon: PhosphorIcons.musicNotes(PhosphorIconsStyle.fill),
                    active: _selectedMusic != null,
                    onTap: _pickMusic,
                  ),
                  const SizedBox(width: 8),
                  _circleToolBtn(
                    icon: PhosphorIcons.images(),
                    onTap: () => _pickImage(ImageSource.gallery),
                  ),
                  const SizedBox(width: 8),
                  _circleToolBtn(
                    icon: PhosphorIcons.camera(),
                    onTap: () => _pickImage(ImageSource.camera),
                  ),
                ],
              ),
            ),

            // Bottom Caption + Instagram Share Buttons ('Your story' & 'Close Friends')
            Positioned(
              left: 16,
              right: 16,
              bottom: MediaQuery.of(context).padding.bottom + 14,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!_isTextStory)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: TextField(
                        controller: _captionController,
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                        decoration: const InputDecoration(
                          hintText: 'Add a caption...',
                          hintStyle: TextStyle(color: Colors.white60),
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => _handlePublish(closeFriends: false),
                          child: Container(
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.add_circle_outline, color: Colors.white, size: 18),
                                const SizedBox(width: 8),
                                Text(
                                  'Your story',
                                  style: AppTextStyles.smBold.copyWith(color: Colors.white),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => _handlePublish(closeFriends: true),
                          child: Container(
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.closeFriendsGreen,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.star, color: Colors.white, size: 18),
                                const SizedBox(width: 6),
                                Text(
                                  'Close Friends',
                                  style: AppTextStyles.smBold.copyWith(color: Colors.white),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMusicStickerPreview() {
    final music = _selectedMusic!;
    return GestureDetector(
      onTap: _pickMusic,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: music.song.artworkUrl.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: music.song.artworkUrl,
                      width: 42,
                      height: 42,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => const Icon(Icons.music_note, color: Colors.white),
                    )
                  : const SizedBox(
                      width: 42,
                      height: 42,
                      child: Icon(Icons.music_note, color: Colors.white),
                    ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    music.song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  Text(
                    '${music.song.artist} • Synced Lyrics',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => setState(() => _selectedMusic = null),
              child: const Icon(Icons.close, color: Colors.white70, size: 18),
            ),
          ],
        ),
      ),
    );
  }

  Widget _circleToolBtn({
    required IconData icon,
    required VoidCallback onTap,
    bool active = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: active ? AppColors.instagramBlue : Colors.black.withValues(alpha: 0.45),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }
}
