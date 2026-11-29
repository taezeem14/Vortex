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

/// Authentic Instagram Notes horizontal tray with non-overlapping floating thought bubbles,
/// animated music equalizer bars, and zero-overflow text scaling.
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
      height: 132,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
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
    final clampedScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(0.85, 1.05);
    final bubbleBg = AppColors.isDark ? const Color(0xFF262626) : Colors.white;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 86,
        margin: const EdgeInsets.only(right: 10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            // Stack holds Avatar + Floating Cloud cleanly without vertical collision
            SizedBox(
              height: 98,
              width: 86,
              child: Stack(
                alignment: Alignment.bottomCenter,
                clipBehavior: Clip.none,
                children: [
                  // Avatar (60px) anchored at bottom
                  Positioned(
                    bottom: 0,
                    child: Container(
                      padding: isCloseFriends ? const EdgeInsets.all(1.8) : EdgeInsets.zero,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: isCloseFriends
                            ? Border.all(color: AppColors.closeFriendsGreen, width: 1.8)
                            : null,
                      ),
                      child: AppAvatar(
                        imageUrl: avatarUrl,
                        radius: 29,
                      ),
                    ),
                  ),

                  // Thought-cloud small connector dots tucked at top-left of avatar
                  Positioned(
                    bottom: 53,
                    left: 20,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: bubbleBg,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.14),
                            blurRadius: 3,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 47,
                    left: 26,
                    child: Container(
                      width: 4.5,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: bubbleBg,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),

                  // Floating Note Pill at top
                  Positioned(
                    top: 0,
                    left: 2,
                    right: 2,
                    child: Center(
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 54, maxWidth: 82, maxHeight: 40),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
                        decoration: BoxDecoration(
                          color: bubbleBg,
                          borderRadius: BorderRadius.circular(14),
                          border: isCloseFriends
                              ? Border.all(color: AppColors.closeFriendsGreen, width: 1.1)
                              : Border.all(
                                  color: AppColors.isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : Colors.black.withValues(alpha: 0.08),
                                  width: 0.5,
                                ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: AppColors.isDark ? 0.32 : 0.10),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: hasNote
                            ? Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (hasMusic)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const _MiniEqualizerIcon(),
                                        const SizedBox(width: 3.5),
                                        Flexible(
                                          child: Text(
                                            note!.songTitle!,
                                            textScaler: TextScaler.linear(clampedScale),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: AppColors.primaryText,
                                              fontSize: 9.8,
                                              fontWeight: FontWeight.w700,
                                              height: 1.1,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  if (note!.text.isNotEmpty)
                                    Text(
                                      note!.text,
                                      textScaler: TextScaler.linear(clampedScale),
                                      maxLines: hasMusic ? 1 : 2,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: hasMusic ? AppColors.mutedText : AppColors.primaryText,
                                        fontSize: hasMusic ? 9.0 : 10.2,
                                        height: 1.12,
                                      ),
                                    ),
                                ],
                              )
                            : Text(
                                'Note...',
                                textScaler: TextScaler.linear(clampedScale),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.mutedText,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w400,
                                  height: 1.1,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              textScaler: TextScaler.linear(clampedScale),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.xsRegular.copyWith(
                color: isCurrentUser ? AppColors.mutedText : AppColors.primaryText,
                fontSize: 11.5,
                height: 1.15,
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
            _bar(3 + v * 5),
            const SizedBox(width: 1.2),
            _bar(8 - v * 4),
            const SizedBox(width: 1.2),
            _bar(4 + v * 4),
          ],
        );
      },
    );
  }

  Widget _bar(double h) {
    return Container(
      width: 1.8,
      height: h,
      decoration: BoxDecoration(
        color: AppColors.instagramBlue,
        borderRadius: BorderRadius.circular(1),
      ),
    );
  }
}
