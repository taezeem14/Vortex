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
    _localStream?.dispose();
    _peerConnection?.dispose();
    _localRenderer.dispose();
    _remoteRenderer.dispose();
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

      _localStream!.getTracks().forEach((track) {
        _peerConnection!.addTrack(track, _localStream!);
      });
    } catch (e) {
      debugPrint('Error getting media devices: $e');
    }

    if (_peerConnection == null) return;

    _peerConnection!.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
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
      await _dialPlayer.play();
    } catch (_) {}
  }

  void _stopDialTone() {
    try {
      _dialPlayer.stop();
    } catch (_) {}
  }

  void _listenToCallDocument() {
    _callSubscription = _callRepository.getCallDocStream(widget.callId).listen((callDoc) {
      if (callDoc == null) return;

      if (callDoc.status == 'ended' || callDoc.status == 'rejected') {
        _stopDialTone();
        _endCallLocally();
      }

      if (!widget.isIncoming && callDoc.status == 'accepted' && callDoc.sdpAnswer != null) {
        _stopDialTone();
        _processSdpAnswer(callDoc.sdpAnswer!);
      }
    });
  }

  void _listenToCandidates() {
    _candidatesSubscription = _callRepository.getIceCandidatesStream(widget.callId).listen((candidatesList) {
      final mySide = widget.isIncoming ? 'callee' : 'caller';
      
      for (var data in candidatesList) {
        final senderSide = data['senderName'];
        if (senderSide != mySide && _peerConnection != null) {
          final candidateMap = Map<String, dynamic>.from(data['candidate']);
          final candidate = RTCIceCandidate(
            candidateMap['candidate'],
            candidateMap['sdpMid'],
            candidateMap['sdpMLineIndex'],
          );
          _peerConnection!.addCandidate(candidate);
        }
      }
    });
  }

  Future<void> _handleOutgoingCallNegotiation() async {
    final offer = await _peerConnection!.createOffer();
    await _peerConnection!.setLocalDescription(offer);
    await _firestoreCallUpdate({'sdpOffer': offer.toMap()});
  }

  Future<void> _handleIncomingCallNegotiation() async {
    final callDoc = await _callRepository.getCallDocStream(widget.callId).first;
    if (callDoc != null && callDoc.sdpOffer != null) {
      final offerDescription = RTCSessionDescription(
        callDoc.sdpOffer!['sdp'],
        callDoc.sdpOffer!['type'],
      );

      await _peerConnection!.setRemoteDescription(offerDescription);

      final answer = await _peerConnection!.createAnswer();
      await _peerConnection!.setLocalDescription(answer);

      await _callRepository.acceptCall(widget.callId, answer.toMap());
      _startDurationTimer();
    }
  }

  Future<void> _processSdpAnswer(Map<String, dynamic> sdpAnswer) async {
    final answerDescription = RTCSessionDescription(
      sdpAnswer['sdp'],
      sdpAnswer['type'],
    );
    await _peerConnection!.setRemoteDescription(answerDescription);
    _startDurationTimer();
  }

  void _startDurationTimer() {
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _callDuration++;
      });
    });
  }

  Future<void> _firestoreCallUpdate(Map<String, dynamic> data) async {
    await FirebaseFirestore.instance.collection('calls').doc(widget.callId).update(data);
  }

  void _endCallLocally() {
    _durationTimer?.cancel();
    _localStream?.getTracks().forEach((track) => track.stop());
    context.pop();
  }

  Future<void> _onEndCallTap() async {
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
    await _callRepository.endCall(widget.callId);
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
