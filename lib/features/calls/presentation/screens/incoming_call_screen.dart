import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/utils/image_utils.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../data/call_repository.dart';
import '../../models/call_model.dart';
import '../../../notifications/models/notification_model.dart';
import '../../../notifications/data/notification_repository.dart';

class IncomingCallScreen extends ConsumerStatefulWidget {
  final CallModel call;

  const IncomingCallScreen({
    super.key,
    required this.call,
  });

  @override
  ConsumerState<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends ConsumerState<IncomingCallScreen> {
  StreamSubscription? _callSub;
  bool _dismissed = false;
  bool _missedNotificationSent = false;
  final AudioPlayer _ringPlayer = AudioPlayer();

  @override
  void initState() {
    super.initState();
    _playRingtone();
    _callSub = CallRepository().getCallDocStream(widget.call.callId).listen((callDoc) {
      if (callDoc == null || callDoc.status == 'ended' || callDoc.status == 'rejected') {
        if (callDoc?.status == 'ended' && !_dismissed && !_missedNotificationSent) {
          _missedNotificationSent = true;
          unawaited(_createMissedCallNotification());
        }
        _dismiss();
      }
    });
  }

  Future<void> _playRingtone() async {
    try {
      await _ringPlayer.setUrl('https://actions.google.com/sounds/v1/office/telephone_ring.ogg');
      await _ringPlayer.setLoopMode(LoopMode.one);
      unawaited(_ringPlayer.play());
    } catch (_) {}
  }

  @override
  void dispose() {
    unawaited(_ringPlayer.stop());
    _ringPlayer.dispose();
    _callSub?.cancel();
    super.dispose();
  }

  Future<void> _createMissedCallNotification() async {
    try {
      final notification = NotificationModel(
        notificationId: '',
        senderId: widget.call.callerId,
        senderName: widget.call.callerName,
        senderPhoto: widget.call.callerPhoto,
        receiverId: widget.call.receiverId,
        type: 'missed_call',
        message: 'Missed video call from ${widget.call.callerName}',
        timestamp: DateTime.now(),
        isRead: false,
      );
      await NotificationRepository().createNotification(notification);
    } catch (_) {}
  }

  void _dismiss() {
    if (_dismissed) return;
    _dismissed = true;
    unawaited(_ringPlayer.stop());
    _callSub?.cancel();
    if (mounted) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/chats');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryBackground,
      body: Stack(
        children: [
          if (widget.call.callerPhoto.isNotEmpty)
            Positioned.fill(
              child: Opacity(
                opacity: 0.25,
                child: ImageUtils.buildUniversalImage(
                  widget.call.callerPhoto,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          
          SafeArea(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Spacer(),
                
                Center(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 140,
                        height: 140,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primaryAccent.withValues(alpha: 0.1),
                        ),
                      )
                      .animate(onPlay: (controller) => controller.repeat())
                      .scale(begin: const Offset(1.0, 1.0), end: const Offset(1.5, 1.5), duration: 1500.ms, curve: Curves.easeOut)
                      .fade(begin: 1.0, end: 0.0, duration: 1500.ms),
                      
                      AppAvatar(
                        imageUrl: widget.call.callerPhoto,
                        radius: 50,
                      ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 24),
                
                Text(
                  widget.call.callerName,
                  style: AppTextStyles.xlBold,
                ),
                const SizedBox(height: 8),
                Text(
                  'Incoming video call...',
                  style: AppTextStyles.baseRegular.copyWith(color: AppColors.mutedText),
                ),
                
                const Spacer(),
                
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40.0, vertical: 32.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      GestureDetector(
                        onTap: () async {
                          _dismissed = true;
                          unawaited(_ringPlayer.stop());
                          _callSub?.cancel();
                          try {
                            await CallRepository().rejectCall(widget.call.callId);
                          } catch (_) {}
                          if (!context.mounted) return;
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/chats');
                          }
                        },
                        child: Column(
                          children: [
                            CircleAvatar(
                              radius: 30,
                              backgroundColor: AppColors.destructive,
                              child: Icon(Icons.call_end, color: Colors.white, size: 28),
                            ),
                            const SizedBox(height: 8),
                            Text('Decline', style: AppTextStyles.xsBold),
                          ],
                        ),
                      ),
                      
                      GestureDetector(
                        onTap: () {
                          _dismissed = true;
                          unawaited(_ringPlayer.stop());
                          _callSub?.cancel();
                          context.pushReplacement('/call/${widget.call.callId}?isIncoming=true');
                        },
                        child: Column(
                          children: [
                            CircleAvatar(
                              radius: 30,
                              backgroundColor: AppColors.primaryAccent,
                              child: Icon(Icons.call, color: Colors.white, size: 28),
                            ),
                            const SizedBox(height: 8),
                            Text('Accept', style: AppTextStyles.xsBold),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
