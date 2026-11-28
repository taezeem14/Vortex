import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/constants/firestore_collections.dart';
import '../../../../core/utils/image_utils.dart';
import '../../../music/models/song_model.dart';
import '../../../music/presentation/widgets/audio_lyrics_sheet.dart';

/// Authentic Instagram Story Highlights horizontal row on Profile Screen.
class HighlightsRow extends StatelessWidget {
  final String userId;
  final bool isMe;

  const HighlightsRow({
    super.key,
    required this.userId,
    required this.isMe,
  });

  Future<void> _createHighlight(BuildContext context) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 50, maxWidth: 900);
    if (picked == null || !context.mounted) return;

    final titleCtrl = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.elevatedSurface,
        title: Text('New highlight', style: AppTextStyles.mdBold),
        content: TextField(
          controller: titleCtrl,
          style: AppTextStyles.baseRegular,
          decoration: const InputDecoration(hintText: 'Highlight name (e.g. Trips, Fits)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: AppColors.mutedText)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, titleCtrl.text.trim()),
            child: Text('Save', style: TextStyle(color: AppColors.instagramBlue)),
          ),
        ],
      ),
    );
    if (title == null || title.isEmpty) return;

    final compressed = await ImageUtils.compressImage(File(picked.path));
    final b64 = base64Encode(await compressed.readAsBytes());
    final dataUri = 'data:image/webp;base64,$b64';

    final ref = FirebaseFirestore.instance
        .collection(FirestoreCollections.users)
        .doc(userId)
        .collection(FirestoreCollections.highlights)
        .doc();

    await ref.set({
      'highlightId': ref.id,
      'title': title,
      'coverUrl': dataUri,
      'mediaType': 'image',
      'mediaURL': dataUri,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  void _openHighlightViewer(BuildContext context, Map<String, dynamic> data) {
    final mediaUrl = data['mediaURL']?.toString() ?? data['coverUrl']?.toString() ?? '';
    final title = data['title']?.toString() ?? 'Highlight';
    final audioTrack = data['audioTrack']?.toString();
    final audioArtist = data['audioArtist']?.toString();
    final highlightId = data['highlightId']?.toString();

    showDialog(
      context: context,
      barrierColor: Colors.black,
      builder: (ctx) => Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (mediaUrl.isNotEmpty)
              ImageUtils.buildUniversalImage(mediaUrl, fit: BoxFit.contain)
            else
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    data['caption']?.toString() ?? title,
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
                                Text(
                                  '$audioTrack • ${audioArtist ?? ''}',
                                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (isMe && highlightId != null)
                    IconButton(
                      icon: Icon(PhosphorIcons.trash(), color: Colors.white70),
                      onPressed: () async {
                        await FirebaseFirestore.instance
                            .collection(FirestoreCollections.users)
                            .doc(userId)
                            .collection(FirestoreCollections.highlights)
                            .doc(highlightId)
                            .delete();
                        if (ctx.mounted) Navigator.pop(ctx);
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
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection(FirestoreCollections.users)
          .doc(userId)
          .collection(FirestoreCollections.highlights)
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty && !isMe) return const SizedBox.shrink();

        return SizedBox(
          height: 98,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            children: [
              ...docs.map((doc) {
                final data = doc.data();
                final title = data['title']?.toString() ?? 'Highlight';
                final coverUrl = data['coverUrl']?.toString() ?? '';
                return Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: GestureDetector(
                    onTap: () => _openHighlightViewer(context, data),
                    child: SizedBox(
                      width: 66,
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(2.5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.borderDivider, width: 1.2),
                            ),
                            child: CircleAvatar(
                              radius: 28,
                              backgroundColor: AppColors.elevatedSurface,
                              backgroundImage: coverUrl.isNotEmpty
                                  ? ImageUtils.getUniversalImageProvider(coverUrl)
                                  : null,
                              child: coverUrl.isEmpty
                                  ? Icon(PhosphorIcons.sparkle(), color: AppColors.primaryText, size: 22)
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.xsRegular.copyWith(color: AppColors.primaryText),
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
                      children: [
                        Container(
                          width: 62,
                          height: 62,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.borderDivider, width: 1.2),
                          ),
                          child: Icon(Icons.add, color: AppColors.primaryText, size: 26),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'New',
                          style: AppTextStyles.xsRegular.copyWith(color: AppColors.primaryText),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
