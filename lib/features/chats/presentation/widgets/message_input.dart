import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:record/record.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/services/supabase_storage_service.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../music/models/song_model.dart';
import '../../../music/presentation/widgets/music_picker_sheet.dart';
import '../../providers/chat_providers.dart';

/// Authentic Instagram Direct Message Input Pill:
/// Left blue Camera circle, 'Message...' input, Mic / Gallery / Sine Music / Emoji icons,
/// switching cleanly to Instagram Blue 'Send' pill when typing!
class MessageInput extends ConsumerStatefulWidget {
  final String chatId;
  final Function(String text) onSendText;
  final Function(File file, String type) onSendMedia;
  final Function(SelectedMusicClip clip)? onSendMusic;
  final String? replyText;
  final VoidCallback? onCancelReply;

  const MessageInput({
    super.key,
    required this.chatId,
    required this.onSendText,
    required this.onSendMedia,
    this.onSendMusic,
    this.replyText,
    this.onCancelReply,
  });

  @override
  ConsumerState<MessageInput> createState() => _MessageInputState();
}

class _MessageInputState extends ConsumerState<MessageInput> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  bool _showSendButton = false;
  final _picker = ImagePicker();

  bool _isRecording = false;
  bool _isSendingVoice = false;
  Timer? _recordTimer;
  int _recordDuration = 0;
  final AudioRecorder _audioRecorder = AudioRecorder();
  String? _localRecordPath;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    if (_isRecording) {
      _audioRecorder.stop().catchError((_) => null);
    }
    _audioRecorder.dispose();
    _recordTimer?.cancel();
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    _focusNode.dispose();
    try {
      ref.read(typingNotifierProvider).cancelTyping(widget.chatId);
    } catch (_) {}
    super.dispose();
  }

  void _onTextChanged() {
    final hasText = _controller.text.trim().isNotEmpty;
    if (hasText != _showSendButton) setState(() => _showSendButton = hasText);
    if (hasText) {
      ref.read(typingNotifierProvider).onUserTyping(widget.chatId);
    } else {
      ref.read(typingNotifierProvider).cancelTyping(widget.chatId);
    }
  }

  void _handleSend() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    widget.onSendText(text);
    _controller.clear();
    ref.read(typingNotifierProvider).cancelTyping(widget.chatId);
  }

  Future<void> _pickMedia(ImageSource source, String type) async {
    try {
      final pickedFile = type == 'image'
          ? await _picker.pickImage(source: source, imageQuality: 50, maxWidth: 1080, maxHeight: 1080)
          : await _picker.pickVideo(source: source);
      if (pickedFile != null && mounted) {
        widget.onSendMedia(File(pickedFile.path), type);
      }
    } catch (e) {
      debugPrint('Error picking media: $e');
    }
  }

  Future<void> _pickMusicToShare() async {
    final clip = await MusicPickerSheet.show(context);
    if (clip != null && mounted) {
      widget.onSendMusic?.call(clip);
    }
  }

  void _showEmojiPicker() {
    FocusScope.of(context).unfocus();
    const emojis = [
      '❤️', '🔥', '😂', '😍', '🥺', '😭', '🙌', '👏',
      '😮', '😢', '😡', '👍', '✨', '💀', '💯', '🎶',
      '😊', '😎', '🥳', '🤩', '🤝', '🫶', '🙏', '👀',
    ];
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.secondaryBackground,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SizedBox(
        height: 220,
        child: GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 6,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
          ),
          itemCount: emojis.length,
          itemBuilder: (_, idx) => GestureDetector(
            onTap: () {
              _controller.text += emojis[idx];
              setState(() => _showSendButton = true);
            },
            child: Center(child: Text(emojis[idx], style: const TextStyle(fontSize: 26))),
          ),
        ),
      ),
    );
  }

  void _startRecording() async {
    if (_isRecording || _isSendingVoice) return;
    try {
      final hasPerm = await _audioRecorder.hasPermission();
      if (!mounted) return;
      if (!hasPerm) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Microphone permission is required for voice messages.')),
        );
        return;
      }
      final tempDir = await getTemporaryDirectory();
      if (!mounted) return;
      final path = '${tempDir.path}${Platform.pathSeparator}voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      _localRecordPath = path;
      await _audioRecorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: path);
      if (mounted) {
        setState(() {
          _isRecording = true;
          _recordDuration = 0;
        });
      }
      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (mounted) {
          setState(() => _recordDuration++);
        } else {
          timer.cancel();
        }
      });
    } catch (e) {
      debugPrint('Voice recording error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not start recording: $e'), backgroundColor: AppColors.destructive),
        );
      }
    }
  }

  void _stopAndSendRecording() async {
    if (_isSendingVoice || !_isRecording) return;
    _recordTimer?.cancel();
    _recordTimer = null;
    final durationLabel = _formatRecordDuration();
    setState(() {
      _isRecording = false;
      _isSendingVoice = true;
      _recordDuration = 0;
    });

    File? recordedFile;
    try {
      final path = await _audioRecorder.stop();
      if (path != null) {
        recordedFile = File(path);
        if (await recordedFile.exists()) {
          final currentUser = ref.read(authStateProvider).value;
          if (currentUser != null) {
            final fileName = 'chats/${widget.chatId}/media/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
            final mediaURL = await SupabaseStorageService.uploadFile(recordedFile, fileName);
            await ref.read(messageRepositoryProvider).sendMessage(
                  chatId: widget.chatId,
                  senderId: currentUser.uid,
                  text: 'Voice message ($durationLabel)',
                  mediaURL: mediaURL,
                  mediaType: 'audio',
                );
            widget.onCancelReply?.call();
          }
        }
      }
    } catch (e) {
      debugPrint('Voice upload error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Voice message failed: $e'), backgroundColor: AppColors.destructive),
        );
      }
    } finally {
      try {
        if (recordedFile != null && await recordedFile.exists()) {
          await recordedFile.delete();
        }
      } catch (_) {}
      if (mounted) {
        setState(() => _isSendingVoice = false);
      }
    }
  }

  void _cancelRecording() async {
    if (_isSendingVoice) return;
    _recordTimer?.cancel();
    _recordTimer = null;
    try {
      await _audioRecorder.stop();
      if (_localRecordPath != null && await File(_localRecordPath!).exists()) {
        await File(_localRecordPath!).delete();
      }
    } catch (_) {}
    if (mounted) {
      setState(() {
        _isRecording = false;
        _recordDuration = 0;
      });
    }
  }

  String _formatRecordDuration() {
    final m = (_recordDuration ~/ 60).toString().padLeft(2, '0');
    final s = (_recordDuration % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.replyText != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.secondaryBackground,
              border: Border(top: BorderSide(color: AppColors.borderDivider, width: 0.5)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Replying to message', style: AppTextStyles.xsBold),
                      Text(
                        widget.replyText!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.xsRegular,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(PhosphorIcons.x(), size: 17, color: AppColors.mutedText),
                  onPressed: widget.onCancelReply,
                ),
              ],
            ),
          ),
        Container(
          color: AppColors.primaryBackground,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          child: SafeArea(
            top: false,
            child: _isRecording
                ? Container(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: AppColors.elevatedSurface,
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: AppColors.instagramLikeRed),
                          onPressed: _cancelRecording,
                        ),
                        const Icon(Icons.mic, color: AppColors.instagramLikeRed, size: 20)
                            .animate(onPlay: (c) => c.repeat(reverse: true))
                            .fade(duration: 450.ms),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text('Recording ${_formatRecordDuration()}', style: AppTextStyles.smBold),
                        ),
                        GestureDetector(
                          onTap: _stopAndSendRecording,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(
                              color: AppColors.instagramBlue,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text('Send', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                          ),
                        ),
                      ],
                    ),
                  )
                : Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.elevatedSurface,
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: Row(
                      children: [
                        // Instagram Blue Camera Circle
                        GestureDetector(
                          onTap: () => _pickMedia(ImageSource.camera, 'image'),
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                              color: AppColors.instagramBlue,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 19),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            focusNode: _focusNode,
                            maxLines: 4,
                            minLines: 1,
                            style: AppTextStyles.smRegular.copyWith(fontSize: 15),
                            decoration: InputDecoration(
                              hintText: 'Message...',
                              hintStyle: AppTextStyles.smMuted.copyWith(fontSize: 15),
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                          ),
                        ),
                        if (_showSendButton)
                          GestureDetector(
                            onTap: _handleSend,
                            child: Container(
                              margin: const EdgeInsets.only(right: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                color: AppColors.instagramBlue,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                'Send',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5),
                              ),
                            ),
                          )
                        else ...[
                          IconButton(
                            icon: Icon(PhosphorIcons.microphone(), color: AppColors.primaryText, size: 22),
                            onPressed: _startRecording,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            constraints: const BoxConstraints(),
                          ),
                          IconButton(
                            icon: Icon(PhosphorIcons.image(), color: AppColors.primaryText, size: 22),
                            onPressed: () => _pickMedia(ImageSource.gallery, 'image'),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            constraints: const BoxConstraints(),
                          ),
                          if (widget.onSendMusic != null)
                            IconButton(
                              icon: Icon(PhosphorIcons.musicNotes(), color: AppColors.primaryText, size: 22),
                              onPressed: _pickMusicToShare,
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              constraints: const BoxConstraints(),
                              tooltip: 'Share Song & Lyrics',
                            ),
                          IconButton(
                            icon: Icon(PhosphorIcons.smiley(), color: AppColors.primaryText, size: 22),
                            onPressed: _showEmojiPicker,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}
