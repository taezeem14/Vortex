import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../models/comment_model.dart';
import '../../providers/feed_provider.dart';
import '../../providers/feed_providers.dart';

class CommentsSheet extends ConsumerStatefulWidget {
  final String postId;

  const CommentsSheet({
    super.key,
    required this.postId,
  });

  @override
  ConsumerState<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends ConsumerState<CommentsSheet> {
  final TextEditingController _commentController = TextEditingController();
  late final Stream<List<CommentModel>> _commentsStream;
  bool _isPosting = false;

  @override
  void initState() {
    super.initState();
    _commentsStream = ref.read(postRepositoryProvider).getCommentsStream(widget.postId);
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submitComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _isPosting) return;

    final currentUserDoc = ref.read(currentUserDocProvider).value;
    if (currentUserDoc == null) return;

    setState(() => _isPosting = true);

    try {
      await ref.read(postRepositoryProvider).addComment(
            postId: widget.postId,
            authorId: currentUserDoc.uid,
            authorName: currentUserDoc.displayName.isNotEmpty
                ? currentUserDoc.displayName
                : currentUserDoc.username,
            authorPhoto: currentUserDoc.photoURL,
            text: text,
          );
      _commentController.clear();
      ref.read(recommendedFeedStateProvider.notifier).incrementCommentCount(widget.postId);
    } catch (e) {
      if (mounted) {
        context.showSnackBar('Failed to post comment: $e', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isPosting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUserDoc = ref.watch(currentUserDocProvider).value;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.7,
        decoration: BoxDecoration(
          color: AppColors.primaryBackground,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            // Slide Handle
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderDivider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Text('Comments', style: AppTextStyles.baseBold),
            const SizedBox(height: 8),
            Divider(color: AppColors.borderDivider, height: 0.5),

            // Comments List
            Expanded(
              child: StreamBuilder<List<CommentModel>>(
                stream: _commentsStream,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: Text('Error loading comments', style: TextStyle(color: Colors.redAccent)),
                    );
                  }
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryAccent),
                      ),
                    );
                  }

                  final comments = snapshot.data ?? [];
                  if (comments.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.chat_bubble_outline, size: 48, color: AppColors.mutedText),
                          const SizedBox(height: 12),
                          Text('No comments yet', style: TextStyle(color: AppColors.mutedText)),
                          const SizedBox(height: 4),
                          Text('Start the conversation!', style: AppTextStyles.xsRegular),
                        ],
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: comments.length,
                    itemBuilder: (context, index) {
                      final comment = comments[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppAvatar(imageUrl: comment.authorPhoto, radius: 18),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  RichText(
                                    text: TextSpan(
                                      children: [
                                        TextSpan(
                                          text: comment.authorName,
                                          style: AppTextStyles.smBold.copyWith(color: AppColors.secondaryAccent),
                                        ),
                                        TextSpan(
                                          text: '  ${comment.text}',
                                          style: AppTextStyles.smRegular.copyWith(color: AppColors.secondaryAccent),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    timeago.format(comment.createdAt),
                                    style: AppTextStyles.xsRegular.copyWith(color: AppColors.mutedText),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),

            Divider(color: AppColors.borderDivider, height: 0.5),

            // Text Input field
            if (currentUserDoc != null)
              Container(
                color: AppColors.secondaryBackground,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: SafeArea(
                  child: Row(
                    children: [
                      AppAvatar(imageUrl: currentUserDoc.photoURL, radius: 16),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _commentController,
                          style: AppTextStyles.smRegular.copyWith(color: AppColors.primaryText),
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(
                            hintText: 'Add a comment...',
                            hintStyle: AppTextStyles.smMuted,
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _isPosting ? null : _submitComment,
                        child: _isPosting
                            ? SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryAccent),
                                ),
                              )
                            : Text(
                                'Post',
                                style: AppTextStyles.smBold.copyWith(color: AppColors.primaryAccent),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
