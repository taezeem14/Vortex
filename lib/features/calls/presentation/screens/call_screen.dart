import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../data/call_repository.dart';
import '../widgets/call_controls.dart';
import '../../../notifications/models/notification_model.dart';
import '../../../notifications/data/notification_repository.dart';

class CallScreen extends ConsumerStatefulWidget {
  final String callId;
  final bool isIncoming;

  const CallScreen({
    super.key,
    required this.callId,
    this.isIncoming = false,
  });

  @override
  ConsumerState<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends ConsumerState<CallScreen> {
  final CallRepository _callRepository = CallRepository();
  
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();
  
  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  
  bool _isMuted = false;
  bool _isVideoOff = false;
  bool _isSpeakerOn = false;
  bool _hasEnded = false;
  bool _remoteDescriptionSet = false;
  final Set<String> _processedCandidateKeys = {};
  final List<RTCIceCandidate> _pendingCandidates = [];

  Offset _pipPosition = const Offset(20, 100);
  StreamSubscription? _callSubscription;
  StreamSubscription? _candidatesSubscription;
  Timer? _durationTimer;
  int _callDuration = 0;
  final AudioPlayer _dialPlayer = AudioPlayer();

  @override
  void initState() {
    super.initState();
    _initRenderers();
    _playDialTone();
  }

  @override
  void dispose() {
    _dialPlayer.dispose();
    _durationTimer?.cancel();
    _callSubscription?.cancel();
    _candidatesSubscription?.cancel();
    _localStream?.getTracks().forEach((t) => t.stop());
    _localStream?.dispose();
    _peerConnection?.dispose();
    _localRenderer.dispose();
    _remoteRenderer.dispose();
    if (!_hasEnded) {
      _hasEnded = true;
      _callRepository.endCall(widget.callId).catchError((_) {});
    }
    super.dispose();
  }

  Future<void> _initRenderers() async {
    await _localRenderer.initialize();
    await _remoteRenderer.initialize();
    _setupWebRTC();
  }

  Future<void> _setupWebRTC() async {
    final Map<String, dynamic> configuration = {
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
        {'urls': 'stun:stun1.l.google.com:19302'},
        {'urls': 'stun:stun2.l.google.com:19302'},
        {'urls': 'stun:stun3.l.google.com:19302'},
        {'urls': 'stun:stun4.l.google.com:19302'},
      ]
    };

    _peerConnection = await createPeerConnection(configuration);

    final Map<String, dynamic> mediaConstraints = {
      'audio': true,
      'video': {
        'facingMode': 'user',
        'width': '640',
        'height': '480',
      }
    };

    try {
      _localStream = await navigator.mediaDevices.getUserMedia(mediaConstraints);
      _localRenderer.srcObject = _localStream;
      if (mounted) setState(() {});

      _localStream!.getTracks().forEach((track) {
        _peerConnection!.addTrack(track, _localStream!);
      });
    } catch (e) {
      debugPrint('Error getting media devices: $e');
    }

    if (_peerConnection == null) return;

    _peerConnection!.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty && mounted) {
        setState(() {
          _remoteRenderer.srcObject = event.streams[0];
        });
      }
    };

    _peerConnection!.onIceCandidate = (RTCIceCandidate candidate) {
      _callRepository.addIceCandidate(
        widget.callId,
        candidate.toMap(),
        widget.isIncoming ? 'callee' : 'caller',
      );
    };

    _listenToCallDocument();
    _listenToCandidates();

    if (widget.isIncoming) {
      await _handleIncomingCallNegotiation();
    } else {
      await _handleOutgoingCallNegotiation();
    }
  }

  Future<void> _playDialTone() async {
    if (widget.isIncoming) return;
    try {
      await _dialPlayer.setUrl('https://actions.google.com/sounds/v1/alarms/phone_alerts_and_rings.ogg');
      await _dialPlayer.setLoopMode(LoopMode.one);
      unawaited(_dialPlayer.play().catchError((_) {}));
    } catch (_) {}
  }

  void _stopDialTone() {
    try {
      _dialPlayer.stop();
    } catch (_) {}
  }

  void _listenToCallDocument() {
    _callSubscription = _callRepository.getCallDocStream(widget.callId).listen(
      (callDoc) {
        if (callDoc == null) return;

        if (callDoc.status == 'ended' || callDoc.status == 'rejected') {
          _stopDialTone();
          _endCallLocally();
          return;
        }

        if (!widget.isIncoming &&
            !_remoteDescriptionSet &&
            callDoc.status == 'accepted' &&
            callDoc.sdpAnswer != null) {
          _stopDialTone();
          _processSdpAnswer(callDoc.sdpAnswer!);
        }
      },
      onError: (_) {},
    );
  }

  Future<void> _flushPendingCandidates() async {
    if (_peerConnection == null || !_remoteDescriptionSet) return;
    final queued = List<RTCIceCandidate>.from(_pendingCandidates);
    _pendingCandidates.clear();
    for (final c in queued) {
      try {
        await _peerConnection!.addCandidate(c);
      } catch (_) {}
    }
  }

  void _listenToCandidates() {
    _candidatesSubscription = _callRepository.getIceCandidatesStream(widget.callId).listen(
      (candidatesList) {
        final mySide = widget.isIncoming ? 'callee' : 'caller';

        for (final data in candidatesList) {
          final senderSide = data['senderName'];
          if (senderSide != mySide && _peerConnection != null && data['candidate'] is Map) {
            final candidateMap = Map<String, dynamic>.from(data['candidate'] as Map);
            final key = '${candidateMap['candidate']}_${candidateMap['sdpMid']}_${candidateMap['sdpMLineIndex']}';
            if (!_processedCandidateKeys.add(key)) continue;

            final candidate = RTCIceCandidate(
              candidateMap['candidate'],
              candidateMap['sdpMid'],
              candidateMap['sdpMLineIndex'],
            );
            if (_remoteDescriptionSet) {
              _peerConnection!.addCandidate(candidate).catchError((_) {});
            } else {
              _pendingCandidates.add(candidate);
            }
          }
        }
      },
      onError: (_) {},
    );
  }

  Future<void> _handleOutgoingCallNegotiation() async {
    final offer = await _peerConnection!.createOffer();
    await _peerConnection!.setLocalDescription(offer);
    await _firestoreCallUpdate({'sdpOffer': offer.toMap()});
  }

  Future<void> _handleIncomingCallNegotiation() async {
    try {
      final callDoc = await _callRepository
          .getCallDocStream(widget.callId)
          .firstWhere(
            (doc) =>
                doc == null ||
                doc.sdpOffer != null ||
                doc.status == 'ended' ||
                doc.status == 'rejected',
          )
          .timeout(const Duration(seconds: 20));
      if (callDoc == null ||
          callDoc.sdpOffer == null ||
          callDoc.status == 'ended' ||
          callDoc.status == 'rejected') {
        return;
      }

      final offerDescription = RTCSessionDescription(
        callDoc.sdpOffer!['sdp'],
        callDoc.sdpOffer!['type'],
      );

      await _peerConnection!.setRemoteDescription(offerDescription);
      _remoteDescriptionSet = true;
      await _flushPendingCandidates();

      final answer = await _peerConnection!.createAnswer();
      await _peerConnection!.setLocalDescription(answer);

      await _callRepository.acceptCall(widget.callId, answer.toMap());
      _startDurationTimer();
    } catch (e) {
      debugPrint('Incoming call negotiation failed: $e');
    }
  }

  Future<void> _processSdpAnswer(Map<String, dynamic> sdpAnswer) async {
    if (_remoteDescriptionSet || _peerConnection == null) return;
    _remoteDescriptionSet = true;
    try {
      final answerDescription = RTCSessionDescription(
        sdpAnswer['sdp'],
        sdpAnswer['type'],
      );
      await _peerConnection!.setRemoteDescription(answerDescription);
      await _flushPendingCandidates();
      _startDurationTimer();
    } catch (e) {
      _remoteDescriptionSet = false;
      debugPrint('Failed processing SDP answer: $e');
    }
  }

  void _startDurationTimer() {
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _callDuration++;
      });
    });
  }

  Future<void> _firestoreCallUpdate(Map<String, dynamic> data) async {
    await FirebaseFirestore.instance.collection('calls').doc(widget.callId).update(data);
  }

  void _endCallLocally() {
    if (_hasEnded) return;
    _hasEnded = true;
    _durationTimer?.cancel();
    _callSubscription?.cancel();
    _candidatesSubscription?.cancel();
    _localStream?.getTracks().forEach((track) => track.stop());
    if (mounted && context.canPop()) {
      context.pop();
    }
  }

  Future<void> _onEndCallTap() async {
    _stopDialTone();
    _callSubscription?.cancel();
    if (!widget.isIncoming && _callDuration == 0) {
      try {
        final callDoc = await _callRepository.getCallDocStream(widget.callId).first;
        if (callDoc != null) {
          final notification = NotificationModel(
            notificationId: '',
            senderId: callDoc.callerId,
            senderName: callDoc.callerName,
            senderPhoto: callDoc.callerPhoto,
            receiverId: callDoc.receiverId,
            type: 'missed_call',
            message: 'Missed video call from ${callDoc.callerName}',
            timestamp: DateTime.now(),
            isRead: false,
          );
          await NotificationRepository().createNotification(notification);
        }
      } catch (_) {}
    }
    try {
      await _callRepository.endCall(widget.callId);
    } catch (_) {}
    _endCallLocally();
  }

  void _toggleMute() {
    if (_localStream == null) return;
    final audioTracks = _localStream!.getAudioTracks();
    if (audioTracks.isEmpty) return;
    final audioTrack = audioTracks.first;
    setState(() {
      _isMuted = !_isMuted;
      audioTrack.enabled = !_isMuted;
    });
  }

  void _toggleVideo() {
    if (_localStream == null) return;
    final videoTracks = _localStream!.getVideoTracks();
    if (videoTracks.isEmpty) return;
    final videoTrack = videoTracks.first;
    setState(() {
      _isVideoOff = !_isVideoOff;
      videoTrack.enabled = !_isVideoOff;
    });
  }

  void _toggleSpeaker() {
    setState(() {
      _isSpeakerOn = !_isSpeakerOn;
      Helper.setSpeakerphoneOn(_isSpeakerOn);
    });
  }

  void _flipCamera() {
    if (_localStream == null) return;
    final videoTracks = _localStream!.getVideoTracks();
    if (videoTracks.isEmpty) return;
    final videoTrack = videoTracks.first;
    Helper.switchCamera(videoTrack);
  }

  String _formatDuration() {
    final minutes = (_callDuration / 60).floor().toString().padLeft(2, '0');
    final seconds = (_callDuration % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: _remoteRenderer.srcObject != null
                ? RTCVideoView(
                    _remoteRenderer,
                    objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                  )
                : Container(
                    color: AppColors.primaryBackground,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryAccent)),
                          const SizedBox(height: 16),
                          Text('Connecting to peer...', style: AppTextStyles.smRegular),
                        ],
                      ),
                    ),
                  ),
          ),

          Positioned(
            left: _pipPosition.dx,
            top: _pipPosition.dy,
            child: GestureDetector(
              onPanUpdate: (details) {
                setState(() {
                  _pipPosition += details.delta;
                });
              },
              child: Container(
                width: 100,
                height: 150,
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.primaryAccent, width: 1.5),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: _localRenderer.srcObject != null && !_isVideoOff
                      ? RTCVideoView(
                          _localRenderer,
                          mirror: true,
                          objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                        )
                      : const Center(
                          child: Icon(Icons.videocam_off, color: Colors.white54, size: 24),
                        ),
                ),
              ),
            ),
          ),

          Positioned(
            top: 50,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _formatDuration(),
                  style: AppTextStyles.smBold.copyWith(color: Colors.white, letterSpacing: 1),
                ),
              ),
            ),
          ),

          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: CallControls(
              isMuted: _isMuted,
              isVideoOff: _isVideoOff,
              isSpeakerOn: _isSpeakerOn,
              onToggleMute: _toggleMute,
              onToggleVideo: _toggleVideo,
              onToggleSpeaker: _toggleSpeaker,
              onFlipCamera: _flipCamera,
              onEndCall: _onEndCallTap,
            ),
          ),
        ],
      ),
    );
  }
}
