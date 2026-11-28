import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../../profile/providers/user_providers.dart';
import '../../models/note_model.dart';
import '../../providers/note_providers.dart';
import 'note_detail_sheet.dart';

/// Authentic Instagram Notes horizontal tray with floating thought-cloud bubbles,
/// animated music equalizer bars, and live song titles.
class NotesTray extends ConsumerWidget {
  const NotesTray({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentUserDoc = ref.watch(currentUserDocProvider).value;
    final currentUid = currentUserDoc?.uid ?? '';
    final activeNotesAsync = ref.watch(activeNotesProvider);
    final myNoteAsync = ref.watch(userNoteProvider(currentUid));
    final myNote = myNoteAsync.value;
    final following = currentUserDoc?.following ?? [];
    final followers = currentUserDoc?.followers ?? [];

    final allNotes = activeNotesAsync.value ?? [];
    final otherNotes = allNotes.where((n) {
      if (n.authorId == currentUid) return false;
      final isMutual = following.contains(n.authorId) && followers.contains(n.authorId);
      final isFollowed = following.contains(n.authorId);
      if (n.isCloseFriends) {
        return isMutual;
      }
      return isFollowed || isMutual;
    }).toList();

    return SizedBox(
      height: 146,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
        children: [
          if (currentUserDoc != null)
            _NoteBubbleTile(
              avatarUrl: currentUserDoc.photoURL,
              label: 'Your note',
              note: myNote,
              isCurrentUser: true,
              onTap: () {
                if (myNote != null) {
                  NoteDetailSheet.show(
                    context,
                    note: myNote,
                    author: currentUserDoc,
                    isMe: true,
                  );
                } else {
                  context.push('/create-note');
                }
              },
            ),
          ...otherNotes.map((note) => _OtherUserNoteTile(note: note)),
        ],
      ),
    );
  }
}

class _OtherUserNoteTile extends ConsumerWidget {
  final NoteModel note;

  const _OtherUserNoteTile({required this.note});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authorAsync = ref.watch(userProfileStreamProvider(note.authorId));
    return authorAsync.when(
      data: (user) {
        if (user == null) return const SizedBox.shrink();
        final trimmedName = user.displayName.trim();
        final first = trimmedName.isNotEmpty ? trimmedName.split(RegExp(r'\s+')).first : '';
        final displayLabel = first.isNotEmpty ? first : user.username;
        return _NoteBubbleTile(
          avatarUrl: user.photoURL,
          label: displayLabel,
          note: note,
          isCurrentUser: false,
          onTap: () {
            NoteDetailSheet.show(
              context,
              note: note,
              author: user,
              isMe: false,
            );
          },
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
    );
  }
}

class _NoteBubbleTile extends StatelessWidget {
  final String avatarUrl;
  final String label;
  final NoteModel? note;
  final bool isCurrentUser;
  final VoidCallback onTap;

  const _NoteBubbleTile({
    required this.avatarUrl,
    required this.label,
    required this.note,
    required this.isCurrentUser,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasNote = note != null;
    final hasMusic = note?.hasMusic == true;
    final isCloseFriends = note?.isCloseFriends == true;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 92,
        margin: const EdgeInsets.only(right: 10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Expanded(
              child: Stack(
                alignment: Alignment.bottomCenter,
                clipBehavior: Clip.none,
                children: [
                  // Avatar
                  Positioned(
                    bottom: 2,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: isCloseFriends
                            ? Border.all(color: AppColors.closeFriendsGreen, width: 2)
                            : null,
                      ),
                      child: AppAvatar(
                        imageUrl: avatarUrl,
                        radius: 34,
                      ),
                    ),
                  ),
                  // Floating Note Thought Cloud
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 34, maxHeight: 46),
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.elevatedSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isCloseFriends
                              ? AppColors.closeFriendsGreen
                              : AppColors.borderDivider,
                          width: isCloseFriends ? 1.2 : 0.6,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.28),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: hasNote
                          ? Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (hasMusic)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const _MiniEqualizerIcon(),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          note!.songTitle!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: AppColors.primaryText,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                if (note!.text.isNotEmpty)
                                  Flexible(
                                    child: Text(
                                      note!.text,
                                      maxLines: hasMusic ? 1 : 2,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: hasMusic ? AppColors.mutedText : AppColors.primaryText,
                                        fontSize: hasMusic ? 9.2 : 10,
                                        height: 1.12,
                                      ),
                                    ),
                                  ),
                              ],
                            )
                          : Center(
                              child: Text(
                                'Note...',
                                style: TextStyle(
                                  color: AppColors.mutedText,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                    ),
                  ),
                  // Thought-cloud small dots (rendered above avatar edge, below cloud)
                  Positioned(
                    top: 42,
                    left: 18,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: AppColors.elevatedSurface,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isCloseFriends
                              ? AppColors.closeFriendsGreen
                              : AppColors.borderDivider,
                          width: 0.7,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 51,
                    left: 25,
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: AppColors.elevatedSurface,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.xsRegular.copyWith(
                color: isCurrentUser ? AppColors.mutedText : AppColors.primaryText,
                fontSize: 11.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniEqualizerIcon extends StatefulWidget {
  const _MiniEqualizerIcon();

  @override
  State<_MiniEqualizerIcon> createState() => _MiniEqualizerIconState();
}

class _MiniEqualizerIconState extends State<_MiniEqualizerIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final v = _ctrl.value;
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _bar(4 + v * 6),
            const SizedBox(width: 1.5),
            _bar(10 - v * 5),
            const SizedBox(width: 1.5),
            _bar(5 + v * 5),
          ],
        );
      },
    );
  }

  Widget _bar(double h) {
    return Container(
      width: 2,
      height: h,
      decoration: BoxDecoration(
        color: AppColors.instagramBlue,
        borderRadius: BorderRadius.circular(1),
      ),
    );
  }
}
