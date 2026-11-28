import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';

class MusicAttributionPill extends StatefulWidget {
  final String? audioTrack;
  final String? audioArtist;
  final bool isTrending;
  final VoidCallback? onTap;

  const MusicAttributionPill({
    super.key,
    this.audioTrack,
    this.audioArtist,
    this.isTrending = false,
    this.onTap,
  });

  @override
  State<MusicAttributionPill> createState() => _MusicAttributionPillState();
}

class _MusicAttributionPillState extends State<MusicAttributionPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final trackName = widget.audioTrack ?? 'Original Audio';
    final artistName = widget.audioArtist != null && widget.audioArtist!.isNotEmpty
        ? ' • ${widget.audioArtist}'
        : (widget.isTrending ? ' • Trending' : '');

    return GestureDetector(
      onTap: widget.onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: widget.isTrending
                ? AppColors.primaryAccent.withValues(alpha: 0.4)
                : AppColors.hairlineBorder,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                return Transform.scale(
                  scale: 0.9 + (_pulseController.value * 0.2),
                  child: Icon(
                    Icons.music_note_rounded,
                    size: 13,
                    color: widget.isTrending
                        ? AppColors.primaryAccent
                        : Colors.white,
                  ),
                );
              },
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                '$trackName$artistName',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.xsRegular.copyWith(
                  color: Colors.white.withValues(alpha: 0.95),
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.2,
                ),
              ),
            ),
            if (widget.isTrending) ...[
              const SizedBox(width: 4),
              Icon(
                Icons.trending_up_rounded,
                size: 12,
                color: AppColors.primaryAccent,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
