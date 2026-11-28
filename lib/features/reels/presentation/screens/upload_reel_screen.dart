import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:video_player/video_player.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../music/models/song_model.dart';
import '../../../music/presentation/widgets/music_picker_sheet.dart';
import '../../providers/reel_providers.dart';

/// Authentic Instagram New Reel Upload Screen with Sine Music Selector (zero Vortex AI).
class UploadReelScreen extends ConsumerStatefulWidget {
  const UploadReelScreen({super.key});

  @override
  ConsumerState<UploadReelScreen> createState() => _UploadReelScreenState();
}

class _UploadReelScreenState extends ConsumerState<UploadReelScreen> {
  File? _videoFile;
  VideoPlayerController? _videoController;
  final TextEditingController _captionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  SelectedMusicClip? _selectedMusic;
  bool _isUploading = false;
  double _uploadProgress = 0.0;

  @override
  void dispose() {
    _captionController.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  Future<void> _pickVideo() async {
    VideoPlayerController? controller;
    try {
      final XFile? pickedFile = await _picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(seconds: 90),
      );
      if (pickedFile == null || !mounted) return;
      final file = File(pickedFile.path);
      controller = VideoPlayerController.file(file);
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      final oldController = _videoController;
      setState(() {
        _videoFile = file;
        _videoController = controller;
      });
      await oldController?.dispose();
      await controller.setLooping(true);
      await controller.play();
    } catch (e) {
      await controller?.dispose();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error picking video: $e'), backgroundColor: AppColors.destructive),
      );
    }
  }

  Future<void> _pickMusic() async {
    final clip = await MusicPickerSheet.show(context, initialSelection: _selectedMusic);
    if (clip != null && mounted) {
      setState(() => _selectedMusic = clip);
    }
  }

  Future<void> _uploadReel() async {
    if (_videoFile == null || _isUploading) {
      if (_videoFile == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a video first.')),
        );
      }
      return;
    }

    final currentUser = ref.read(authStateProvider).value;
    if (currentUser == null) return;

    await _videoController?.pause();
    if (!mounted) return;

    setState(() {
      _isUploading = true;
      _uploadProgress = 0.15;
    });

    try {
      final repo = ref.read(reelRepositoryProvider);
      final rawPath = _videoFile!.path;
      final dot = rawPath.lastIndexOf('.');
      final ext = (dot != -1 && dot < rawPath.length - 1)
          ? rawPath.substring(dot + 1).toLowerCase()
          : 'mp4';
      final safeExt = ['mp4', 'mov', 'webm', 'mkv'].contains(ext) ? ext : 'mp4';
      final storagePath =
          'reels/${currentUser.uid}/${DateTime.now().millisecondsSinceEpoch}.$safeExt';
      if (mounted) setState(() => _uploadProgress = 0.45);
      final videoUrl = await repo.uploadVideo(_videoFile!, storagePath);
      if (!mounted) return;
      setState(() => _uploadProgress = 0.85);

      await repo.createReel(
        authorId: currentUser.uid,
        videoURL: videoUrl,
        caption: _captionController.text.trim(),
        music: _selectedMusic,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Reel shared!')),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload failed: $e'), backgroundColor: AppColors.destructive),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isUploading,
      child: Scaffold(
      backgroundColor: AppColors.primaryBackground,
      appBar: AppBar(
        backgroundColor: AppColors.primaryBackground,
        leading: IconButton(
          icon: Icon(PhosphorIcons.x(), color: _isUploading ? AppColors.mutedText : AppColors.primaryText),
          onPressed: _isUploading ? null : () => context.pop(),
        ),
        title: Text('New reel', style: AppTextStyles.mdBold),
        actions: [
          if (!_isUploading)
            TextButton(
              onPressed: _uploadReel,
              child: Text(
                'Share',
                style: AppTextStyles.baseBold.copyWith(
                  color: _videoFile != null ? AppColors.instagramBlue : AppColors.mutedText,
                ),
              ),
            ),
        ],
      ),
      body: _isUploading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(value: _uploadProgress, color: AppColors.instagramBlue),
                  const SizedBox(height: 16),
                  Text('Sharing Reel... ${(_uploadProgress * 100).round()}%', style: AppTextStyles.baseBold),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(
                  child: GestureDetector(
                    onTap: _pickVideo,
                    child: SizedBox(
                      height: 320,
                      child: AspectRatio(
                        aspectRatio: 9 / 16,
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.secondaryBackground,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.borderDivider),
                          ),
                          child: _videoController != null && _videoController!.value.isInitialized
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: VideoPlayer(_videoController!),
                                )
                              : Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(PhosphorIcons.filmReel(), size: 42, color: AppColors.mutedText),
                                    const SizedBox(height: 10),
                                    Text('Select video', style: AppTextStyles.smMuted),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _captionController,
                  maxLines: 3,
                  style: AppTextStyles.baseRegular,
                  decoration: InputDecoration(
                    hintText: 'Write a caption and add hashtags...',
                    hintStyle: AppTextStyles.smMuted,
                  ),
                ),
                const SizedBox(height: 14),
                Divider(color: AppColors.borderDivider, height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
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
                    _selectedMusic != null ? _selectedMusic!.song.title : 'Add audio',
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
              ],
            ),
      ),
    );
  }
}
