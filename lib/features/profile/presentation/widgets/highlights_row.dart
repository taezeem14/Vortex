import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/constants/firestore_collections.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/supabase_storage_service.dart';
import '../../../../core/utils/image_utils.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../music/models/song_model.dart';
import '../../../music/presentation/widgets/audio_lyrics_sheet.dart';

final _userHighlightsProvider = StreamProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, userId) {
  final authUser = ref.watch(authStateProvider).value;
  if (authUser == null || userId.isEmpty) return Stream.value(const []);
  return FirebaseFirestore.instance
      .collection(FirestoreCollections.users)
      .doc(userId)
      .collection(FirestoreCollections.highlights)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((snap) => snap.docs.map((d) => {'id': d.id, ...d.data()}).toList());
});

/// Authentic Instagram Story Highlights horizontal row on Profile Screen.
class HighlightsRow extends ConsumerWidget {
  final String userId;
  final bool isMe;

  const HighlightsRow({
    super.key,
    required this.userId,
    required this.isMe,
  });

  Future<void> _createHighlight(BuildContext context) async {
    if (userId.isEmpty) return;
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 70, maxWidth: 1080);
    if (picked == null || !context.mounted) return;

    final titleCtrl = TextEditingController();
    String? title;
    try {
      title = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.elevatedSurface,
          title: Text('New highlight', style: AppTextStyles.mdBold),
          content: TextField(
            controller: titleCtrl,
            style: AppTextStyles.baseRegular,
            decoration: InputDecoration(
              hintText: 'Highlight name (e.g. Trips, Fits)',
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: AppColors.borderDivider),
              ),
              focusedBorder: const UnderlineInputBorder(
                borderSide: BorderSide(color: AppColors.instagramBlue),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: AppColors.mutedText)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, titleCtrl.text.trim()),
              child: const Text('Save', style: TextStyle(color: AppColors.instagramBlue)),
            ),
          ],
        ),
      );
    } finally {
      titleCtrl.dispose();
    }
    if (title == null || title.isEmpty) return;

    try {
      final docRef = FirebaseFirestore.instance
          .collection(FirestoreCollections.users)
          .doc(userId)
          .collection(FirestoreCollections.highlights)
          .doc();

      final String mediaUrl;
      if (kIsWeb) {
        final bytes = await picked.readAsBytes();
        mediaUrl = await SupabaseStorageService.uploadBytes(
          bytes,
          'avatars/$userId/highlights/${docRef.id}.jpg',
        );
      } else {
        final compressed = await ImageUtils.compressImage(File(picked.path));
        mediaUrl = await SupabaseStorageService.uploadFile(
          compressed,
          'avatars/$userId/highlights/${docRef.id}.webp',
        );
      }

      await docRef.set({
        'highlightId': docRef.id,
        'title': title,
        'coverUrl': mediaUrl,
        'mediaType': 'image',
        'mediaURL': mediaUrl,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      if (context.mounted) {
        context.showSnackBar('Failed to create highlight: $e', isError: true);
      }
    }
  }

  void _openHighlightViewer(BuildContext context, Map<String, dynamic> data) {
    final mediaType = data['mediaType']?.toString() ?? 'image';
    final mediaUrl = data['mediaURL']?.toString() ?? data['coverUrl']?.toString() ?? '';
    final isTextOnly = mediaType == 'text' || mediaUrl.isEmpty;
    final title = data['title']?.toString() ?? 'Highlight';
    final audioTrack = data['audioTrack']?.toString();
    final audioArtist = data['audioArtist']?.toString();
    final highlightId = data['highlightId']?.toString() ?? data['id']?.toString();

    showDialog(
      context: context,
      barrierColor: Colors.black,
      builder: (ctx) => Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (!isTextOnly)
              ImageUtils.buildUniversalImage(mediaUrl, fit: BoxFit.contain)
            else
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    (data['caption']?.toString().isNotEmpty == true)
                        ? data['caption'].toString()
                        : title,
                    style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            Positioned(
              top: MediaQuery.of(ctx).padding.top + 12,
              left: 16,
              right: 12,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
                        ),
                        if (audioTrack != null && audioTrack.isNotEmpty)
                          GestureDetector(
                            onTap: () {
                              AudioLyricsSheet.show(
                                ctx,
                                song: Song(
                                  id: data['songId']?.toString() ?? 'hl_$highlightId',
                                  title: audioTrack,
                                  artist: audioArtist ?? '',
                                  duration: const Duration(minutes: 3, seconds: 30),
                                  artworkUrl: data['audioArtworkUrl']?.toString() ?? '',
                                  streamUrl: '',
                                ),
                                clipStartMs: (data['clipStartMs'] as num?)?.toInt() ?? 0,
                              );
                            },
                            child: Row(
                              children: [
                                const Icon(Icons.music_note_rounded, color: Colors.white, size: 13),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    '$audioTrack • ${audioArtist ?? ''}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (isMe && highlightId != null && highlightId.isNotEmpty)
                    IconButton(
                      icon: Icon(PhosphorIcons.trash(), color: Colors.white70),
                      onPressed: () async {
                        try {
                          await FirebaseFirestore.instance
                              .collection(FirestoreCollections.users)
                              .doc(userId)
                              .collection(FirestoreCollections.highlights)
                              .doc(highlightId)
                              .delete();
                          if (ctx.mounted) Navigator.pop(ctx);
                        } catch (e) {
                          if (ctx.mounted) {
                            ctx.showSnackBar('Failed to delete highlight: $e', isError: true);
                          }
                        }
                      },
                    ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final highlightsAsync = ref.watch(_userHighlightsProvider(userId));
    final docs = highlightsAsync.value ?? const [];
    if (docs.isEmpty && !isMe) return const SizedBox.shrink();
    final clampedScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(0.85, 1.10);

    return SizedBox(
      height: 102,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        children: [
          ...docs.map((data) {
            final title = data['title']?.toString() ?? 'Highlight';
            final coverUrl = data['coverUrl']?.toString() ?? '';
            return Padding(
              padding: const EdgeInsets.only(right: 14),
              child: GestureDetector(
                onTap: () => _openHighlightViewer(context, data),
                child: SizedBox(
                  width: 66,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.borderDivider, width: 1.0),
                        ),
                        child: CircleAvatar(
                          backgroundColor: AppColors.elevatedSurface,
                          backgroundImage: coverUrl.isNotEmpty
                              ? ImageUtils.getUniversalImageProvider(coverUrl)
                              : null,
                          onBackgroundImageError: coverUrl.isNotEmpty ? (_, _) {} : null,
                          child: coverUrl.isEmpty
                              ? Icon(PhosphorIcons.sparkle(), color: AppColors.primaryText, size: 22)
                              : null,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        title,
                        textScaler: TextScaler.linear(clampedScale),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.xsRegular.copyWith(
                          color: AppColors.primaryText,
                          fontSize: 11.5,
                          height: 1.15,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          if (isMe)
            GestureDetector(
              onTap: () => _createHighlight(context),
              child: SizedBox(
                width: 66,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.borderDivider, width: 1.0),
                      ),
                      child: Icon(Icons.add, color: AppColors.primaryText, size: 26),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'New',
                      textScaler: TextScaler.linear(clampedScale),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.xsRegular.copyWith(
                        color: AppColors.primaryText,
                        fontSize: 11.5,
                        height: 1.15,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
