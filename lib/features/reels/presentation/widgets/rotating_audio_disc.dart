import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';

class RotatingAudioDisc extends StatefulWidget {
  final bool isPlaying;
  final String? audioTrack;

  const RotatingAudioDisc({
    super.key,
    required this.isPlaying,
    this.audioTrack,
  });

  @override
  State<RotatingAudioDisc> createState() => _RotatingAudioDiscState();
}

class _RotatingAudioDiscState extends State<RotatingAudioDisc>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rotationController;

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    if (widget.isPlaying) {
      _rotationController.repeat();
    }
  }

  @override
  void didUpdateWidget(RotatingAudioDisc oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying != oldWidget.isPlaying) {
      if (widget.isPlaying) {
        _rotationController.repeat();
      } else {
        _rotationController.stop();
      }
    }
  }

  @override
  void dispose() {
    _rotationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _rotationController,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const RadialGradient(
            colors: [
              Color(0xFF282828),
              Color(0xFF141414),
              Color(0xFF000000),
            ],
            stops: [0.3, 0.7, 1.0],
          ),
          border: Border.all(
            color: AppColors.hairlineBorder,
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.6),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primaryAccent,
              boxShadow: [
                BoxShadow(
                  color: AppColors.primaryAccent.withValues(alpha: 0.5),
                  blurRadius: 6,
                ),
              ],
            ),
            child: const Icon(
              Icons.music_note,
              size: 11,
              color: Colors.black,
            ),
          ),
        ),
      ),
    );
  }
}
