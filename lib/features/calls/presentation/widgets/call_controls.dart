import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../../../../app/theme/app_colors.dart';

class CallControls extends StatelessWidget {
  final bool isMuted;
  final bool isVideoOff;
  final bool isSpeakerOn;
  final VoidCallback onToggleMute;
  final VoidCallback onToggleVideo;
  final VoidCallback onToggleSpeaker;
  final VoidCallback onFlipCamera;
  final VoidCallback onEndCall;

  const CallControls({
    super.key,
    required this.isMuted,
    required this.isVideoOff,
    required this.isSpeakerOn,
    required this.onToggleMute,
    required this.onToggleVideo,
    required this.onToggleSpeaker,
    required this.onFlipCamera,
    required this.onEndCall,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildControlButton(
            icon: isSpeakerOn ? PhosphorIcons.speakerHigh() : PhosphorIcons.speakerLow(),
            color: isSpeakerOn ? AppColors.primaryAccent : Colors.white24,
            onPressed: onToggleSpeaker,
          ),
          _buildControlButton(
            icon: isVideoOff ? PhosphorIcons.videoCameraSlash() : PhosphorIcons.videoCamera(),
            color: isVideoOff ? AppColors.destructive : Colors.white24,
            onPressed: onToggleVideo,
          ),
          _buildControlButton(
            icon: isMuted ? PhosphorIcons.microphoneSlash() : PhosphorIcons.microphone(),
            color: isMuted ? AppColors.destructive : Colors.white24,
            onPressed: onToggleMute,
          ),
          _buildControlButton(
            icon: PhosphorIcons.cameraRotate(),
            color: Colors.white24,
            onPressed: onFlipCamera,
          ),
          GestureDetector(
            onTap: onEndCall,
            child: CircleAvatar(
              radius: 28,
              backgroundColor: AppColors.destructive,
              child: Icon(Icons.call_end, color: Colors.white, size: 28),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return CircleAvatar(
      radius: 24,
      backgroundColor: color == AppColors.primaryAccent || color == AppColors.destructive
          ? color
          : Colors.white12,
      child: IconButton(
        icon: Icon(
          icon,
          color: color == AppColors.primaryAccent || color == AppColors.destructive
              ? Colors.black
              : Colors.white,
          size: 22,
        ),
        onPressed: onPressed,
      ),
    );
  }
}
