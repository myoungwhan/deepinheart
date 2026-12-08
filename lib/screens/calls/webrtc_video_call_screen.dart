import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:deepinheart/Controller/Viewmodel/setting_provider.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:deepinheart/config/webrtc_config.dart';
import 'package:deepinheart/screens/calls/video_call_screen.dart';
import 'package:deepinheart/screens/calls/widgets/call_rating_dialog.dart';
import 'package:deepinheart/screens/calls/widgets/coin_balance_widget.dart';
import 'package:deepinheart/services/call_permissions.dart';
import 'package:deepinheart/services/call_state_manager.dart';
import 'package:deepinheart/services/consult_now_coin_ui.dart';
import 'package:deepinheart/utils/coin_balance_helper.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:get/get.dart' hide navigator;
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

/// WebRTC video call using the same Firestore signaling + billing flow as
/// [WebrtcVoiceCallScreen], with local/remote [RTCVideoRenderer]s.
class WebRTCVideoCallScreen extends StatefulWidget {
  final String counselorName;
  final String channelName;
  final int userId;
  final double counselorRate;
  final int? appointmentId;
  final int? counselorId;
  final String? counselorImage;
  final bool isCounselor;
  final bool isTroat;

  const WebRTCVideoCallScreen({
    Key? key,
    required this.counselorName,
    required this.channelName,
    required this.userId,
    this.counselorRate = 50.0,
    this.appointmentId,
    this.counselorId,
    this.counselorImage,
    required this.isCounselor,
    required this.isTroat,
  }) : super(key: key);

  @override
  State<WebRTCVideoCallScreen> createState() => _WebRTCVideoCallScreenState();
}

class _WebRTCVideoCallScreenState extends State<WebRTCVideoCallScreen>
    with WidgetsBindingObserver {
  static const int _firestoreMaxRetries = 5;
  static const Duration _firestoreInitialBackoff = Duration(milliseconds: 700);

  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  bool _isCaller = false;
  bool _remoteDescriptionSet = false;

  final FirebaseFirestore _firestore = FirebaseFirestore.instanceFor(
    app: Firebase.app(),
    databaseId: 'deepinheart',
  );
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      _callDocSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _candidatesSubscription;

  RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();
  bool _renderersInitialized = false;
  /// Bumped whenever local PiP renderer is recreated (forces new RTCVideoView).
  int _localPipGeneration = 0;
  bool _isRebindingLocalPreview = false;
  bool _localPreviewRebindQueued = false;

  bool _isJoined = false;
  bool _isMuted = false;
  bool _isCameraEnabled = true;
  bool _isSpeakerEnabled = true;
  bool _isLoading = true;
  int? _remoteUid;
  bool _remotePeerHadJoined = false;
  Timer? _callTimer;
  Timer? _coinDeductionTimer;
  Timer? _coinUpdateApiTimer;
  Duration _callDuration = Duration.zero;

  double _coinsLeft = 0.0;
  int _initialCoins = 0;
  int _estimatedMinutesLeft = 0;
  bool _isCounselor = false;

  late double coinsPerMinute;
  late double coinsPerSecond;
  static const int LOW_COINS_THRESHOLD = 100;

  bool _lowCoinsWarningShown = false;
  bool _lessMinuteWarningShown = false;
  bool _isInitialized = false;

  String _appointmentType = '';

  /// User is locally ready but still waiting for counselor's Firestore offer.
  bool _isWaitingForCounselorOffer = false;

  /// True after the Firestore call room exists (offer set or answer written).
  /// Gates ICE candidate writes so we never write under a missing parent doc.
  bool _signalingRoomReady = false;

  /// ICE gathered before the call doc exists — flushed once room is ready.
  final List<RTCIceCandidate> _pendingIceCandidates = [];

  bool _isReconnecting = false;
  Timer? _reconnectTimer;

  bool _isEndingCall = false;
  bool _endTimeSent = false;
  bool _hasHandledSessionEnd = false;
  bool _isDisposed = false;
  DateTime? _coinBillingStartedAt;

  int _iceRestartAttempts = 0;

  String? get _adminTurnConfig {
    try {
      if (!mounted) return null;
      final mediaUrl =
          context.read<SettingProvider>().settings?.mediaServerUrl.trim() ??
              '';
      if (mediaUrl.toLowerCase().startsWith('turn:') ||
          mediaUrl.toLowerCase().startsWith('turns:')) {
        return mediaUrl;
      }
    } catch (_) {}
    return null;
  }

  /// STUN + admin TURN, or short-lived public TURN when admin URL is only HTTP.
  Future<Map<String, dynamic>> _resolveRtcConfig() {
    return WebRTCConfig.resolvePeerConnectionConfig(_adminTurnConfig);
  }

  @override
  void initState() {
    super.initState();
    CallStateManager.enterCallUi(widget.appointmentId);
    WidgetsBinding.instance.addObserver(this);

    coinsPerMinute = widget.counselorRate;
    coinsPerSecond = coinsPerMinute / 60.0;

    _initializeCoinsAndCall();
  }

  @override
  void dispose() {
    CallStateManager.leaveCallUi();
    WidgetsBinding.instance.removeObserver(this);
    _dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    switch (state) {
      case AppLifecycleState.resumed:
        CallStateManager.clearCallState();
        break;
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        _saveCurrentCallState();
        break;
      default:
        break;
    }
  }

  void _saveCurrentCallState() {
    if (!_isJoined || _remoteUid == null) return;

    CallStateManager.saveCallState(
      callType: 'video',
      channelName: widget.channelName,
      counselorName: widget.counselorName,
      userId: widget.userId,
      counselorRate: widget.counselorRate,
      appointmentId: widget.appointmentId,
      counselorId: widget.counselorId,
      counselorImage: widget.counselorImage,
      isCounselor: widget.isCounselor,
      callDurationSeconds: _callDuration.inSeconds,
      coinsLeft: _coinsLeft,
      isTroat: widget.isTroat,
    );
  }

  Future<void> _dispose() async {
    if (_isDisposed) return;
    _isDisposed = true;

    try {
      // Only wipe a waiting room with no answer. Deleting after answer while ICE
      // is still connecting strands the user on a dead offer/answer pair.
      if (_isCaller && !_remotePeerHadJoined) {
        try {
          final snap = await _firestore
              .collection('calls')
              .doc(widget.channelName)
              .get();
          final data = snap.data();
          final hasAnswer = data != null && data['answer'] != null;
          final status = data?['status']?.toString();
          if (!hasAnswer && status != 'active') {
            await _cleanupCallDocument();
          }
        } catch (_) {
          // Best-effort cleanup only.
        }
      }

      _callTimer?.cancel();
      _coinDeductionTimer?.cancel();
      _coinUpdateApiTimer?.cancel();
      _reconnectTimer?.cancel();

      await _callDocSubscription?.cancel();
      _callDocSubscription = null;
      await _candidatesSubscription?.cancel();
      _candidatesSubscription = null;

      _localRenderer.srcObject = null;
      _remoteRenderer.srcObject = null;

      if (_localStream != null) {
        for (var track in _localStream!.getTracks()) {
          track.stop();
        }
        await _localStream!.dispose();
        _localStream = null;
      }

      if (_peerConnection != null) {
        await _peerConnection!.close();
        _peerConnection = null;
      }

      if (_renderersInitialized) {
        await _localRenderer.dispose();
        await _remoteRenderer.dispose();
        _renderersInitialized = false;
      }
    } catch (e) {
      debugPrint('Error during dispose: $e');
    }
  }

  Future<void> _initializeCoinsAndCall() async {
    try {
      final userViewModel = Provider.of<UserViewModel>(context, listen: false);

      _isCounselor = widget.isCounselor;
      setState(() {});

      await fetchAppointmentType();

      if (!_isCounselor && userViewModel.userModel != null) {
        final user = userViewModel.userModel;
        if (user != null && user.data.coins != null) {
          setState(() {
            _coinsLeft = user.data.coins!.toDouble();
            _initialCoins = user.data.coins!;
            _estimatedMinutesLeft = (_coinsLeft / coinsPerMinute).floor();
            _isInitialized = true;
          });

          if (CoinBalanceHelper.shouldBillSessionLive(_appointmentType) &&
              _coinsLeft < coinsPerMinute) {
            _showInsufficientCoinsDialog();
            return;
          }
        } else {
          setState(() {
            _coinsLeft = 1000.0;
            _initialCoins = 1000;
            _estimatedMinutesLeft = (_coinsLeft / coinsPerMinute).floor();
            _isInitialized = true;
          });
        }
      } else if (_isCounselor) {
        setState(() {
          _isInitialized = true;
        });
      }

      await _initWebRTC();
    } catch (e) {
      debugPrint('❌ Error initializing coins: $e');
      setState(() {
        _coinsLeft = 1000.0;
        _initialCoins = 1000;
        _estimatedMinutesLeft = (_coinsLeft / coinsPerMinute).floor();
        _isInitialized = true;
      });
      await _initWebRTC();
    }
  }

  Future<Map<String, dynamic>?> fetchAppointmentType() async {
    if (widget.appointmentId == null) return null;

    try {
      final userViewModel = Provider.of<UserViewModel>(context, listen: false);
      final token = userViewModel.userModel?.data.token;

      if (token == null || token.isEmpty) return null;

      final response = await http.get(
        Uri.parse(
          '${ApiEndPoints.BASE_URL}appointment/${widget.appointmentId}',
        ),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data'] != null) {
          final appointmentData = data['data'];
          _appointmentType = appointmentData['type']?.toString() ?? '';
          return appointmentData;
        }
      }
      return null;
    } catch (e) {
      debugPrint('❌ Error fetching appointment type: $e');
      return null;
    }
  }

  Future<void> _initWebRTC() async {
    try {
      setState(() {
        _isLoading = true;
      });

      if (!_renderersInitialized) {
        await _localRenderer.initialize();
        await _remoteRenderer.initialize();
        _renderersInitialized = true;
      }

      final permissionsGranted = await _requestPermissions();
      if (!permissionsGranted) {
        setState(() {
          _isLoading = false;
        });
        Get.snackbar(
          'Permission Required'.tr,
          'Camera and microphone permissions are required for video calls'.tr,
          backgroundColor: Colors.orange,
          colorText: Colors.white,
          duration: const Duration(seconds: 5),
          snackPosition: SnackPosition.TOP,
          margin: EdgeInsets.all(20),
          borderRadius: 10,
          icon: const Icon(Icons.videocam_off, color: Colors.white),
          shouldIconPulse: true,
        );
        return;
      }

      try {
        _localStream = await navigator.mediaDevices.getUserMedia({
          'audio': true,
          'video': {
            'facingMode': 'user',
          },
        });
      } catch (e) {
        debugPrint('❌ Failed to get camera/mic: $e');
        if (mounted) {
          setState(() => _isLoading = false);
          Get.snackbar(
            'Camera Error'.tr,
            'Failed to access camera or microphone.'.tr,
            backgroundColor: Colors.red,
            colorText: Colors.white,
            duration: const Duration(seconds: 5),
            snackPosition: SnackPosition.TOP,
          );
        }
        return;
      }

      _localRenderer.srcObject = _localStream;

      _peerConnection = await createPeerConnection(await _resolveRtcConfig());

      _localStream!.getTracks().forEach((track) {
        _peerConnection!.addTrack(track, _localStream!);
      });

      _setupPeerConnectionHandlers();

      // Local media ready — dismiss full-screen connecting overlay.
      if (mounted) {
        setState(() {
          _isJoined = true;
          _isLoading = false;
        });
      }

      try {
        await Helper.setSpeakerphoneOn(_isSpeakerEnabled);
      } catch (e) {
        debugPrint('⚠️ Could not set speakerphone: $e');
      }

      await _setupFirestoreSignaling();
    } catch (e) {
      debugPrint('❌ WebRTC initialization error: $e');
      if (e.toString().contains('Counselor has not joined')) {
        return;
      }
      // User may join before counselor; stale cache / deleted room must not
      // surface as a fatal Initialization Error — keep waiting UI.
      if (!widget.isCounselor && _isFirestoreNotFoundError(e)) {
        debugPrint(
          'ℹ️ Ignoring Firestore not-found during user video wait: $e',
        );
        if (mounted) {
          setState(() {
            _isLoading = false;
            _isWaitingForCounselorOffer = true;
          });
        }
        return;
      }
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isWaitingForCounselorOffer = false;
        });
        Get.snackbar(
          'Initialization Error'.tr,
          'Failed to initialize video call: ${e.toString()}'.tr,
          backgroundColor: Colors.red,
          colorText: Colors.white,
          duration: const Duration(seconds: 5),
          snackPosition: SnackPosition.TOP,
          margin: EdgeInsets.all(20),
          borderRadius: 10,
          icon: const Icon(Icons.error_outline, color: Colors.white),
          shouldIconPulse: true,
        );
      }
    }
  }

  void _setupPeerConnectionHandlers() {
    if (_peerConnection == null) return;

    _peerConnection!.onIceCandidate = (RTCIceCandidate candidate) {
      if (candidate.candidate == null) return;
      if (!_signalingRoomReady) {
        _pendingIceCandidates.add(candidate);
        return;
      }
      _writeIceCandidate(candidate);
    };

    _peerConnection!.onIceConnectionState = (RTCIceConnectionState state) {
      switch (state) {
        case RTCIceConnectionState.RTCIceConnectionStateConnected:
        case RTCIceConnectionState.RTCIceConnectionStateCompleted:
          _onPeerConnected();
          break;
        case RTCIceConnectionState.RTCIceConnectionStateDisconnected:
          _onPeerTemporarilyDisconnected();
          break;
        case RTCIceConnectionState.RTCIceConnectionStateFailed:
          _onPeerConnectionFailed();
          break;
        default:
          break;
      }
    };

    _peerConnection!.onTrack = (RTCTrackEvent event) {
      debugPrint('🎥 Remote track: ${event.track.kind}');
      if (event.streams.isNotEmpty && mounted) {
        setState(() {
          _remoteRenderer.srcObject = event.streams[0];
        });
        // Remote surface can steal/kill the local texture — recreate PiP.
        _scheduleLocalPreviewRebind();
      }
    };
  }

  void _scheduleLocalPreviewRebind() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isDisposed) return;
      unawaited(_rebindLocalPreview());
      // Second pass after remote SurfaceView settles (Android white-PiP race).
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        if (mounted && !_isDisposed) unawaited(_rebindLocalPreview());
      });
    });
  }

  /// Recreate local RTCVideoRenderer so PiP texture survives peer connect.
  Future<void> _rebindLocalPreview() async {
    if (_localStream == null || _isDisposed || !mounted) return;
    if (_isRebindingLocalPreview) {
      _localPreviewRebindQueued = true;
      return;
    }
    _isRebindingLocalPreview = true;

    try {
      // Keep camera track on if UI still expects video.
      if (_isCameraEnabled) {
        for (final track in _localStream!.getVideoTracks()) {
          track.enabled = true;
        }
      }

      final oldRenderer = _localRenderer;
      try {
        oldRenderer.srcObject = null;
      } catch (_) {}

      final next = RTCVideoRenderer();
      await next.initialize();
      if (!mounted || _isDisposed) {
        await next.dispose();
        return;
      }
      next.srcObject = _localStream;

      _localRenderer = next;
      _localPipGeneration++;
      if (mounted) setState(() {});

      try {
        await oldRenderer.dispose();
      } catch (_) {}
    } catch (e) {
      debugPrint('⚠️ rebindLocalPreview failed: $e');
      try {
        _localRenderer.srcObject = _localStream;
        if (mounted) setState(() {});
      } catch (_) {}
    } finally {
      _isRebindingLocalPreview = false;
      if (_localPreviewRebindQueued && mounted && !_isDisposed) {
        _localPreviewRebindQueued = false;
        unawaited(_rebindLocalPreview());
      }
    }
  }

  void _writeIceCandidate(RTCIceCandidate candidate) {
    final collection = _isCaller ? 'callerCandidates' : 'calleeCandidates';
    unawaited(() async {
      try {
        await _retryFirestoreOperation(
          operationName: 'write ICE candidate',
          operation: () => _firestore
              .collection('calls')
              .doc(widget.channelName)
              .collection(collection)
              .add({
            'candidate': candidate.candidate,
            'sdpMid': candidate.sdpMid,
            'sdpMLineIndex': candidate.sdpMLineIndex,
          }),
        );
      } catch (e) {
        // Room may have been recreated; buffer until next ready flush.
        debugPrint('⚠️ ICE candidate write failed, buffering: $e');
        _pendingIceCandidates.add(candidate);
      }
    }());
  }

  void _markSignalingRoomReadyAndFlushIce() {
    _signalingRoomReady = true;
    if (_pendingIceCandidates.isEmpty) return;
    final pending = List<RTCIceCandidate>.from(_pendingIceCandidates);
    _pendingIceCandidates.clear();
    for (final candidate in pending) {
      _writeIceCandidate(candidate);
    }
    debugPrint('🧊 Flushed ${pending.length} buffered ICE candidates');
  }

  Future<void> _setupFirestoreSignaling() async {
    final callDoc = _firestore.collection('calls').doc(widget.channelName);
    debugPrint(
      '📞 Video join channel=${widget.channelName} '
      'isCounselor=${widget.isCounselor} appointmentId=${widget.appointmentId}',
    );

    // Counselor owns the offer. Reuse an in-flight answered room when possible
    // so we do not strand a user who already answered the previous offer.
    if (widget.isCounselor) {
      _isCaller = true;
      try {
        final existing = await callDoc.get();
        final data = existing.data();
        final status = data?['status']?.toString();
        final hasAnswer = data != null && data['answer'] != null;
        final hasOffer = data != null && data['offer'] != null;
        final isLiveRoom =
            hasOffer && (status == 'waiting' || status == 'active');

        if (isLiveRoom && hasAnswer && status == 'active') {
          debugPrint(
            '📞 Counselor rejoin on live room ${widget.channelName} — '
            'creating replacement offer (user will re-answer)',
          );
        }
      } catch (_) {}

      await _cleanupCallDocument();
      debugPrint(
        '📞 Counselor creating fresh offer on ${widget.channelName} '
        'isCaller=$_isCaller',
      );
      await _createCallOffer(callDoc);
      return;
    }

    // User waits for a server-confirmed counselor offer; retry if the room
    // was deleted / only existed in local cache (not-found on answer).
    _isCaller = false;
    while (mounted && !_isDisposed) {
      final offerData = await _waitForCounselorOffer(callDoc);
      if (!mounted || _isDisposed) return;
      if (offerData == null) {
        debugPrint(
          'ℹ️ Offer wait ended without data on ${widget.channelName} '
          '(disposed or cancelled)',
        );
        return;
      }

      debugPrint(
        '📞 User answering offer on ${widget.channelName} '
        'isCaller=$_isCaller status=${offerData['status']}',
      );
      final answered = await _answerCall(callDoc, offerData);
      if (answered) return;

      debugPrint(
        'ℹ️ Answer aborted (missing/stale room) — recreate PC and wait again',
      );
      await _resetPeerConnectionForRetry();
    }
  }

  /// Listen until counselor offer exists, or the screen is disposed.
  /// Does not time out into Initialization Error — user may join first.
  /// Cache hits are server-confirmed so we never miss a live offer.
  Future<Map<String, dynamic>?> _waitForCounselorOffer(
    DocumentReference<Map<String, dynamic>> callDoc,
  ) async {
    if (mounted) {
      setState(() => _isWaitingForCounselorOffer = true);
    }

    final completer = Completer<Map<String, dynamic>?>();
    StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? subscription;
    Timer? softRemindTimer;
    var softRemindShown = false;

    void finish(Map<String, dynamic>? data) {
      if (!completer.isCompleted) {
        completer.complete(data);
      }
    }

    Future<void> tryAcceptOffer(
      DocumentSnapshot<Map<String, dynamic>> snapshot,
    ) async {
      if (!mounted || _isDisposed || completer.isCompleted) return;

      Future<void> acceptIfLive(Map<String, dynamic>? data, bool exists) async {
        if (!exists ||
            data == null ||
            data['status'] == 'ended' ||
            data['offer'] == null) {
          return;
        }
        finish(Map<String, dynamic>.from(data));
      }

      if (snapshot.metadata.isFromCache) {
        try {
          final fresh =
              await callDoc.get(const GetOptions(source: Source.server));
          if (!mounted || _isDisposed || completer.isCompleted) return;
          await acceptIfLive(fresh.data(), fresh.exists);
        } catch (e) {
          debugPrint('⚠️ Server confirm of cached offer failed: $e');
        }
        return;
      }

      await acceptIfLive(snapshot.data(), snapshot.exists);
    }

    try {
      subscription = callDoc
          .snapshots(includeMetadataChanges: true)
          .listen(
        (snapshot) {
          tryAcceptOffer(snapshot);
        },
        onError: (Object e) {
          debugPrint('❌ Offer wait listener error: $e');
          finish(null);
        },
      );

      // Soft tip only — does not end the wait or show Initialization Error.
      softRemindTimer = Timer(const Duration(seconds: 60), () {
        if (!mounted ||
            _isDisposed ||
            softRemindShown ||
            completer.isCompleted) {
          return;
        }
        softRemindShown = true;
        Get.snackbar(
          'Waiting'.tr,
          'Waiting for counselor to join the call...'.tr,
          backgroundColor: Colors.orange,
          colorText: Colors.white,
          snackPosition: SnackPosition.TOP,
          duration: const Duration(seconds: 4),
        );
      });

      return await completer.future;
    } finally {
      softRemindTimer?.cancel();
      await subscription?.cancel();
      if (mounted) {
        setState(() => _isWaitingForCounselorOffer = false);
      }
    }
  }

  /// Recreate peer connection after a failed answer so a fresh offer can apply.
  Future<void> _resetPeerConnectionForRetry() async {
    _remoteDescriptionSet = false;
    _signalingRoomReady = false;
    _pendingIceCandidates.clear();

    await _candidatesSubscription?.cancel();
    _candidatesSubscription = null;
    await _callDocSubscription?.cancel();
    _callDocSubscription = null;

    try {
      await _peerConnection?.close();
    } catch (_) {}
    _peerConnection = null;

    if (!mounted || _isDisposed || _localStream == null) return;

    _peerConnection = await createPeerConnection(await _resolveRtcConfig());
    _localStream!.getTracks().forEach((track) {
      _peerConnection!.addTrack(track, _localStream!);
    });
    _setupPeerConnectionHandlers();
    await _rebindLocalPreview();
  }

  Future<void> _createCallOffer(
    DocumentReference<Map<String, dynamic>> callDoc,
  ) async {
    final offer = await _peerConnection!.createOffer({
      'offerToReceiveAudio': true,
      'offerToReceiveVideo': true,
    });
    await _peerConnection!.setLocalDescription(offer);

    await _retryFirestoreOperation(
      operationName: 'store call offer',
      operation: () => callDoc.set({
        'offer': {'type': offer.type, 'sdp': offer.sdp},
        'status': 'waiting',
        'callMode': 'video',
        'callerUid': widget.userId,
        'createdAt': FieldValue.serverTimestamp(),
      }),
    );

    _markSignalingRoomReadyAndFlushIce();

    _callDocSubscription = callDoc.snapshots().listen((snapshot) {
      final data = snapshot.data();
      if (data == null) return;

      if (data['answer'] != null && !_remoteDescriptionSet) {
        _setRemoteAnswer(data['answer']);
      }

      if (data['status'] == 'ended' &&
          !_isEndingCall &&
          !_hasHandledSessionEnd) {
        _handleRemoteCallEnded();
      }
    });

    _candidatesSubscription =
        callDoc.collection('calleeCandidates').snapshots().listen((snapshot) {
      for (var change in snapshot.docChanges) {
        if (change.type == DocumentChangeType.added) {
          final data = change.doc.data()!;
          _peerConnection?.addCandidate(
            RTCIceCandidate(
              data['candidate'],
              data['sdpMid'],
              data['sdpMLineIndex'],
            ),
          );
        }
      }
    });
  }

  /// Returns true when answer was stored; false when room missing/stale so
  /// the caller should wait for a fresh counselor offer.
  Future<bool> _answerCall(
    DocumentReference<Map<String, dynamic>> callDoc,
    Map<String, dynamic> callData,
  ) async {
    try {
      // Confirm the offer still exists on the server (not just local cache).
      final fresh = await callDoc.get(const GetOptions(source: Source.server));
      if (!fresh.exists) {
        debugPrint(
          'ℹ️ Call doc missing on server for ${widget.channelName} — resume wait',
        );
        return false;
      }
      final serverData = fresh.data();
      if (serverData == null ||
          serverData['status'] == 'ended' ||
          serverData['offer'] == null) {
        debugPrint(
          'ℹ️ Call doc invalid/ended on server for ${widget.channelName} — resume wait',
        );
        return false;
      }

      final offerData = serverData['offer'] is Map
          ? Map<String, dynamic>.from(serverData['offer'] as Map)
          : callData['offer'];
      final offer = RTCSessionDescription(offerData['sdp'], offerData['type']);
      await _peerConnection!.setRemoteDescription(offer);
      _remoteDescriptionSet = true;

      final answer = await _peerConnection!.createAnswer();
      await _peerConnection!.setLocalDescription(answer);

      await _retryFirestoreOperation(
        operationName: 'store call answer',
        operation: () => callDoc.set(
          {
            'answer': {'type': answer.type, 'sdp': answer.sdp},
            'status': 'active',
            'calleeUid': widget.userId,
          },
          SetOptions(merge: true),
        ),
      );

      _markSignalingRoomReadyAndFlushIce();

      // One-shot: load ICE candidates already gathered while counselor was waiting.
      try {
        final existing =
            await callDoc.collection('callerCandidates').get();
        for (final doc in existing.docs) {
          final data = doc.data();
          await _peerConnection?.addCandidate(
            RTCIceCandidate(
              data['candidate'],
              data['sdpMid'],
              data['sdpMLineIndex'],
            ),
          );
        }
      } catch (e) {
        debugPrint('⚠️ Failed to load existing callerCandidates: $e');
      }

      _candidatesSubscription =
          callDoc.collection('callerCandidates').snapshots().listen((snapshot) {
        for (var change in snapshot.docChanges) {
          if (change.type == DocumentChangeType.added) {
            final data = change.doc.data()!;
            _peerConnection?.addCandidate(
              RTCIceCandidate(
                data['candidate'],
                data['sdpMid'],
                data['sdpMLineIndex'],
              ),
            );
          }
        }
      });

      _watchCallDocumentAsCallee(callDoc);

      return true;
    } catch (e) {
      _remoteDescriptionSet = false;
      _signalingRoomReady = false;
      _pendingIceCandidates.clear();
      if (_isFirestoreNotFoundError(e)) {
        debugPrint(
          'ℹ️ Answer write not-found on ${widget.channelName} — resume wait: $e',
        );
        return false;
      }
      rethrow;
    }
  }

  /// After answering, keep watching so a counselor room wipe / new offer
  /// can be re-answered instead of leaving both sides stuck.
  void _watchCallDocumentAsCallee(
    DocumentReference<Map<String, dynamic>> callDoc,
  ) {
    String? answeredOfferSdp;
    _callDocSubscription?.cancel();
    _callDocSubscription = callDoc.snapshots().listen((snapshot) async {
      if (_isDisposed || _isEndingCall || _hasHandledSessionEnd) return;

      if (!snapshot.exists || snapshot.data() == null) {
        debugPrint(
          'ℹ️ Call doc removed on ${widget.channelName} — wait for new offer',
        );
        await _resetPeerConnectionForRetry();
        if (!mounted || _isDisposed) return;
        final offerData = await _waitForCounselorOffer(callDoc);
        if (offerData == null || !mounted || _isDisposed) return;
        await _answerCall(callDoc, offerData);
        return;
      }

      final data = snapshot.data()!;
      if (data['status'] == 'ended') {
        _handleRemoteCallEnded();
        return;
      }

      final offer = data['offer'];
      final offerSdp = offer is Map ? offer['sdp']?.toString() : null;
      answeredOfferSdp ??= offerSdp;

      // Counselor recreated the room with a new offer while we stayed on-call UI.
      if (data['status'] == 'waiting' &&
          offerSdp != null &&
          answeredOfferSdp != null &&
          offerSdp != answeredOfferSdp &&
          !_remotePeerHadJoined) {
        debugPrint(
          'ℹ️ New counselor offer on ${widget.channelName} — re-answering',
        );
        answeredOfferSdp = offerSdp;
        await _resetPeerConnectionForRetry();
        if (!mounted || _isDisposed) return;
        await _answerCall(callDoc, data);
      }
    });
  }

  Future<void> _setRemoteAnswer(Map<String, dynamic> answerData) async {
    if (_remoteDescriptionSet || _peerConnection == null) return;
    _remoteDescriptionSet = true;

    try {
      final answer = RTCSessionDescription(
        answerData['sdp'],
        answerData['type'],
      );
      await _peerConnection!.setRemoteDescription(answer);
    } catch (e) {
      debugPrint('❌ Error setting remote answer: $e');
      _remoteDescriptionSet = false;
    }
  }

  Future<void> _cleanupCallDocument() async {
    try {
      final docRef = _firestore.collection('calls').doc(widget.channelName);
      final existing = await docRef.get();
      if (!existing.exists) {
        debugPrint('ℹ️ No existing call doc to clean up on ${widget.channelName}');
        return;
      }

      final batch = _firestore.batch();

      final callerCandidates =
          await docRef.collection('callerCandidates').get();
      for (var doc in callerCandidates.docs) {
        batch.delete(doc.reference);
      }

      final calleeCandidates =
          await docRef.collection('calleeCandidates').get();
      for (var doc in calleeCandidates.docs) {
        batch.delete(doc.reference);
      }

      batch.delete(docRef);
      await batch.commit();
    } catch (e) {
      debugPrint('Error cleaning up call document: $e');
    }
  }

  bool _isFirestoreUnavailableError(Object error) {
    if (error is FirebaseException) {
      return error.plugin == 'cloud_firestore' && error.code == 'unavailable';
    }
    return false;
  }

  bool _isFirestoreNotFoundError(Object error) {
    if (error is FirebaseException) {
      return error.plugin == 'cloud_firestore' && error.code == 'not-found';
    }
    final text = error.toString();
    return text.contains('cloud_firestore/not-found') ||
        (text.contains('not-found') && text.toLowerCase().contains('firestore'));
  }

  Future<T> _retryFirestoreOperation<T>({
    required String operationName,
    required Future<T> Function() operation,
  }) async {
    var delay = _firestoreInitialBackoff;
    Object? lastError;

    for (var attempt = 1; attempt <= _firestoreMaxRetries; attempt++) {
      try {
        return await operation();
      } catch (error) {
        lastError = error;
        if (!_isFirestoreUnavailableError(error) ||
            attempt == _firestoreMaxRetries) {
          rethrow;
        }
        debugPrint(
          '⚠️ Firestore transient failure ($operationName) '
          '$attempt/$_firestoreMaxRetries, retry in ${delay.inMilliseconds}ms',
        );
        await Future.delayed(delay);
        delay *= 2;
      }
    }

    throw lastError ??
        FirebaseException(
          plugin: 'cloud_firestore',
          code: 'unknown',
          message: 'Firestore operation failed: $operationName',
        );
  }

  void _onPeerConnected() {
    if (!mounted || _hasHandledSessionEnd) return;

    _isReconnecting = false;
    _reconnectTimer?.cancel();

    if (_remoteUid == null) {
      setState(() {
        _remoteUid = 1;
        _remotePeerHadJoined = true;
      });

      // Local RTCVideoView often loses its texture after remote joins.
      _scheduleLocalPreviewRebind();

      _startCallTimer();

      if (_isCounselor) {
        if (CoinBalanceHelper.shouldBillSessionLive(_appointmentType)) {
          _sendStartTimeApi();
        }
      } else {
        if (CoinBalanceHelper.shouldBillSessionLive(_appointmentType)) {
          _startCoinDeduction();
          _startCoinUpdateApiTimer();
        }
      }
    }
  }

  void _onPeerTemporarilyDisconnected() {
    if (!mounted || _hasHandledSessionEnd) return;
    _isReconnecting = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 30), () {
      if (mounted && _isReconnecting && !_hasHandledSessionEnd) {
        _onPeerConnectionFailed();
      }
    });
  }

  void _onPeerConnectionFailed() {
    if (!mounted || _hasHandledSessionEnd) return;

    _isReconnecting = false;
    _reconnectTimer?.cancel();

    if (_remoteUid != null) {
      setState(() {
        _remoteUid = null;
      });
      _stopCallTimer();
      _stopCoinDeduction();
      _stopCoinUpdateApiTimer();
      _handleSessionEnded();
      return;
    }

    // Before giving up, try a limited ICE restart / re-offer cycle.
    if (_iceRestartAttempts < WebRTCConfig.maxReconnectionAttempts) {
      _iceRestartAttempts++;
      debugPrint(
        '🔁 ICE failed — restart attempt $_iceRestartAttempts/'
        '${WebRTCConfig.maxReconnectionAttempts}',
      );
      unawaited(_attemptIceRestart());
      return;
    }

    if (mounted) {
      setState(() {
        _isLoading = false;
      });
      Get.snackbar(
        'Connection Failed'.tr,
        'Unable to connect to the call. Please try again.'.tr,
        backgroundColor: Colors.red,
        colorText: Colors.white,
        duration: const Duration(seconds: 5),
        snackPosition: SnackPosition.TOP,
        margin: EdgeInsets.all(20),
        borderRadius: 10,
        icon: const Icon(Icons.wifi_off, color: Colors.white),
        shouldIconPulse: true,
      );
    }
  }

  Future<void> _attemptIceRestart() async {
    if (!mounted || _isDisposed || _hasHandledSessionEnd) return;

    final callDoc = _firestore.collection('calls').doc(widget.channelName);
    try {
      await _resetPeerConnectionForRetry();
      if (!mounted || _isDisposed) return;

      if (_isCaller) {
        await _cleanupCallDocument();
        await _createCallOffer(callDoc);
      } else {
        final offerData = await _waitForCounselorOffer(callDoc);
        if (offerData == null || !mounted || _isDisposed) return;
        await _answerCall(callDoc, offerData);
      }
    } catch (e) {
      debugPrint('❌ ICE restart failed: $e');
      if (mounted && !_hasHandledSessionEnd) {
        Get.snackbar(
          'Connection Failed'.tr,
          'Unable to connect to the call. Please try again.'.tr,
          backgroundColor: Colors.red,
          colorText: Colors.white,
          snackPosition: SnackPosition.TOP,
        );
      }
    }
  }

  void _handleRemoteCallEnded() {
    if (_hasHandledSessionEnd || _isEndingCall) return;
    _hasHandledSessionEnd = true;

    if (mounted) {
      setState(() {
        _remoteUid = null;
      });
      _stopCallTimer();
      _stopCoinDeduction();
      _stopCoinUpdateApiTimer();
      _handleSessionEnded();
    }
  }

  Future<bool> _requestPermissions() =>
      CallPermissions.request(needCamera: true);

  void _startCallTimer() {
    if (_callTimer == null || !_callTimer!.isActive) {
      _callTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (mounted) {
          setState(() {
            _callDuration =
                Duration(seconds: _callDuration.inSeconds + 1);
          });
        }
      });
    }
  }

  void _stopCallTimer() {
    _callTimer?.cancel();
    _callTimer = null;
  }

  void _startCoinDeduction() {
    if (_isCounselor) return;

    if (_coinDeductionTimer == null || !_coinDeductionTimer!.isActive) {
      _coinBillingStartedAt = DateTime.now();
      _applyMinuteBucketCoins();

      _coinDeductionTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (mounted && _isInitialized && _remoteUid != null) {
          _applyMinuteBucketCoins();

          if (_coinsLeft <= LOW_COINS_THRESHOLD && !_lowCoinsWarningShown) {
            _lowCoinsWarningShown = true;
            _showLowCoinsWarning();
          }

          if (_estimatedMinutesLeft < 1 &&
              _coinsLeft > 0 &&
              !_lessMinuteWarningShown) {
            _lessMinuteWarningShown = true;
            _showLessMinuteWarning();
          }

          if (_coinsLeft <= 0 || _coinsLeft < coinsPerMinute) {
            timer.cancel();
            _endCall(showRating: true);
          }
        }
      });
    }
  }

  void _applyMinuteBucketCoins() {
    final startedAt = _coinBillingStartedAt ?? DateTime.now();
    final elapsedSeconds = DateTime.now().difference(startedAt).inSeconds;
    if (!mounted) return;
    setState(() {
      _coinsLeft = ConsultNowCoinUi.coinsLeft(
        initialCoins: _initialCoins,
        coinsPerMinute: coinsPerMinute,
        elapsedSeconds: elapsedSeconds,
      );
      _estimatedMinutesLeft = ConsultNowCoinUi.estimatedMinutesLeft(
        _coinsLeft,
        coinsPerMinute,
      );
    });
  }

  void _stopCoinDeduction() {
    _coinDeductionTimer?.cancel();
    _coinDeductionTimer = null;
  }

  void _startCoinUpdateApiTimer() {
    if (_isCounselor || widget.appointmentId == null) return;
    _coinUpdateApiTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      if (mounted && _isJoined && _remoteUid != null) {}
    });
  }

  void _stopCoinUpdateApiTimer() {
    _coinUpdateApiTimer?.cancel();
    _coinUpdateApiTimer = null;
  }

  Future<void> _sendStartTimeApi() async {
    if (!_isCounselor) return;
    if (!CoinBalanceHelper.shouldBillSessionLive(_appointmentType)) return;
    if (widget.appointmentId == null) return;

    try {
      final userViewModel = Provider.of<UserViewModel>(context, listen: false);
      final token = userViewModel.userModel?.data.token;
      if (token == null || token.isEmpty) return;

      final now = DateTime.now();
      final startTime =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';

      final request = http.MultipartRequest(
        'POST',
        Uri.parse(ApiEndPoints.UPDATE_TIME),
      );
      request.headers['Authorization'] = 'Bearer $token';
      request.fields['appointment_id'] = widget.appointmentId.toString();
      request.fields['start_time'] = startTime;
      await request.send();
    } catch (e) {
      debugPrint('❌ start_time API: $e');
    }
  }

  Future<void> _sendEndTimeApi() async {
    if (_endTimeSent) return;
    if (!CoinBalanceHelper.shouldBillSessionLive(_appointmentType)) return;
    if (widget.appointmentId == null) return;

    _endTimeSent = true;

    try {
      final userViewModel = Provider.of<UserViewModel>(context, listen: false);
      final token = userViewModel.userModel?.data.token;
      if (token == null || token.isEmpty) return;

      final now = DateTime.now();
      final endTime =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';

      final durationInMinutes = _callDuration.inSeconds / 60.0;
      final coinsBasedOnDuration =
          (durationInMinutes * coinsPerMinute).toInt().toString();

      final request = http.MultipartRequest(
        'POST',
        Uri.parse(ApiEndPoints.UPDATE_TIME),
      );
      request.headers['Authorization'] = 'Bearer $token';
      request.fields['appointment_id'] = widget.appointmentId.toString();
      request.fields['end_time'] = endTime;
      request.fields['duration_seconds'] = _callDuration.inSeconds.toString();
      request.fields['coins'] = coinsBasedOnDuration;
      await request.send();
    } catch (e) {
      debugPrint('❌ end_time API: $e');
    }
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final twoDigitMinutes = twoDigits(duration.inMinutes.remainder(60));
    final twoDigitSeconds = twoDigits(duration.inSeconds.remainder(60));
    return '${twoDigits(duration.inHours)}:$twoDigitMinutes:$twoDigitSeconds';
  }

  Future<void> _toggleMute() async {
    setState(() {
      _isMuted = !_isMuted;
    });
    _localStream?.getAudioTracks().forEach((track) {
      track.enabled = !_isMuted;
    });
  }

  Future<void> _toggleCamera() async {
    setState(() {
      _isCameraEnabled = !_isCameraEnabled;
    });
    _localStream?.getVideoTracks().forEach((track) {
      track.enabled = _isCameraEnabled;
    });
  }

  Future<void> _switchCamera() async {
    if (_localStream == null) return;
    final tracks = _localStream!.getVideoTracks();
    if (tracks.isEmpty) return;
    try {
      await Helper.switchCamera(tracks.first);
    } catch (e) {
      debugPrint('⚠️ switchCamera: $e');
    }
  }

  Future<void> _toggleSpeaker() async {
    setState(() {
      _isSpeakerEnabled = !_isSpeakerEnabled;
    });
    try {
      await Helper.setSpeakerphoneOn(_isSpeakerEnabled);
    } catch (e) {
      debugPrint('⚠️ speaker: $e');
    }
  }

  Future<void> _endCall({bool showRating = true}) async {
    if (_isEndingCall) return;
    _isEndingCall = true;

    await CallStateManager.clearCallState();

    try {
      await _firestore.collection('calls').doc(widget.channelName).update({
        'status': 'ended',
      });
    } catch (e) {
      debugPrint('Firestore end update: $e');
    }

    final bool counselorAcceptedCall = _remotePeerHadJoined;

    if (!_isCounselor) {
      if (counselorAcceptedCall) {
        await _sendEndTimeApi();
        await _completeAppointmentApi();
      }

      if (showRating &&
          counselorAcceptedCall &&
          widget.appointmentId != null &&
          widget.counselorId != null) {
        final appointmentId = widget.appointmentId!;
        final counselorId = widget.counselorId!;
        final counselorName = widget.counselorName;
        final counselorImage = widget.counselorImage;
        final callDuration = _callDuration;

        await _dispose();

        if (mounted) {
          Navigator.of(context).pop();
        }
        await Future.delayed(const Duration(milliseconds: 300));
        await Get.dialog(
          CallRatingDialog(
            appointmentId: appointmentId,
            counselorId: counselorId,
            counselorName: counselorName,
            counselorImage: counselorImage,
            callDuration: callDuration,
          ),
          barrierDismissible: false,
        );
        return;
      }
    } else {
      // Counselor hangup: settle on server so revenue is not left at ₩0 if the
      // user client only calls complete-appointment without end_time.
      if (_remotePeerHadJoined) {
        await _sendEndTimeApi();
      }
      final userVm = Provider.of<UserViewModel>(context, listen: false);
      final coinPrice =
          context.read<SettingProvider>().coinPricePerUnit;
      final durationMinutes = _callDuration.inSeconds / 60.0;
      final coinsUsed = durationMinutes * coinsPerMinute;
      // Instant dashboard cards; API refresh reconciles in background.
      userVm.applyOptimisticSessionEnd(
        duration: _callDuration,
        coinsUsed: coinsUsed,
        coinPricePerUnit: coinPrice,
        sessionConnected: _remotePeerHadJoined,
      );
      await _dispose();
      Get.back();
      // Refresh Reservation list once dashboard is visible again (+ delayed retries).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        userVm.refreshCounselorHomeAfterConsultation();
      });
      return;
    }

    await _dispose();
    Get.back();
  }

  Future<void> _completeAppointmentApi() async {
    if (widget.appointmentId == null || widget.counselorId == null) return;

    final appointmentData = await fetchAppointmentType();
    if (appointmentData == null) return;
    if (appointmentData['counselor_status'].toString().toLowerCase() ==
        'pending') {
      if (mounted) Navigator.of(context).pop();
      return;
    }

    try {
      final userViewModel = Provider.of<UserViewModel>(context, listen: false);
      final token = userViewModel.userModel?.data.token;
      if (token == null || token.isEmpty) return;

      await http.post(
        Uri.parse('${ApiEndPoints.BASE_URL}complete-appointment'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'appointment_id': widget.appointmentId,
          'counselor_id': widget.counselorId,
        }),
      );
    } catch (e) {
      debugPrint('❌ complete-appointment: $e');
    }
  }

  void _showEndCallConfirmation() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        title: CustomText(
          text: 'End Call?'.tr,
          fontSize: FontConstants.font_18,
          weight: FontWeightConstants.bold,
          color: context.themed(Colors.black87, Colors.white),
        ),
        content: CustomText(
          text: 'Are you sure you want to end this call?'.tr,
          fontSize: FontConstants.font_14,
          weight: FontWeightConstants.regular,
          color: context.textSecondaryColor(Colors.black54),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: CustomText(
              text: 'Cancel'.tr,
              fontSize: FontConstants.font_14,
              weight: FontWeightConstants.medium,
              color: context.textSecondaryColor(Colors.grey[600]!),
            ),
          ),
          TextButton(
            onPressed: () {
              Get.back();
              _endCall();
            },
            child: CustomText(
              text: 'End Call'.tr,
              fontSize: FontConstants.font_14,
              weight: FontWeightConstants.bold,
              color: Colors.red,
            ),
          ),
        ],
      ),
    );
  }

  void _showInsufficientCoinsDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        title: CustomText(
          text: 'Insufficient Coins'.tr,
          fontSize: FontConstants.font_18,
          weight: FontWeightConstants.bold,
          color: context.themed(Colors.black87, Colors.white),
        ),
        content: CustomText(
          text: 'You don\'t have enough coins for this call. Please recharge.'.tr,
          fontSize: FontConstants.font_14,
          weight: FontWeightConstants.regular,
          color: context.textSecondaryColor(Colors.black54),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Get.back();
              Get.back();
            },
            child: CustomText(
              text: 'Go Back'.tr,
              fontSize: FontConstants.font_14,
              weight: FontWeightConstants.medium,
              color: context.textSecondaryColor(Colors.grey[600]!),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleSessionEnded() async {
    if (!_isCounselor &&
        widget.appointmentId != null &&
        widget.counselorId != null) {
      final appointmentId = widget.appointmentId!;
      final counselorId = widget.counselorId!;
      final counselorName = widget.counselorName;
      final counselorImage = widget.counselorImage;
      final callDuration = _callDuration;

      final bool counselorAcceptedCall = _remotePeerHadJoined;

      if (counselorAcceptedCall) {
        // Settle coins via end_time before complete — otherwise Completed shows ₩0.
        await _sendEndTimeApi();
        await _completeAppointmentApi();
      }

      try {
        await _firestore.collection('calls').doc(widget.channelName).update({
          'status': 'ended',
        });
      } catch (_) {}

      await _dispose();

      if (mounted) {
        Navigator.of(context).pop();
      }

      if (counselorAcceptedCall) {
        await Future.delayed(const Duration(milliseconds: 600));
        await Get.dialog(
          CallRatingDialog(
            appointmentId: appointmentId,
            counselorId: counselorId,
            counselorName: counselorName,
            counselorImage: counselorImage,
            callDuration: callDuration,
          ),
          barrierDismissible: false,
        );
      }
      return;
    }

    try {
      await _firestore.collection('calls').doc(widget.channelName).update({
        'status': 'ended',
      });
    } catch (_) {}

    await _dispose();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  void _showLowCoinsWarning() {
    Get.snackbar(
      '⚠️ Low Coins Warning'.tr,
      'You have less than $LOW_COINS_THRESHOLD coins remaining.'.tr,
      backgroundColor: Colors.orange,
      colorText: Colors.white,
      snackPosition: SnackPosition.TOP,
      duration: const Duration(seconds: 5),
      margin: EdgeInsets.all(20),
      borderRadius: 10,
      icon: const Icon(Icons.warning_amber, color: Colors.white),
      shouldIconPulse: true,
    );
  }

  void _showLessMinuteWarning() {
    Get.snackbar(
      '⚠️ Call Ending Soon'.tr,
      'Less than 1 minute remaining. Please recharge to continue.'.tr,
      backgroundColor: Colors.red,
      colorText: Colors.white,
      snackPosition: SnackPosition.TOP,
      duration: const Duration(seconds: 10),
      margin: EdgeInsets.all(20),
      borderRadius: 10,
      icon: const Icon(Icons.timer_off, color: Colors.white),
      shouldIconPulse: true,
      isDismissible: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildRemoteLayer(),
            Positioned(
              top: 12.h,
              right: 12.w,
              child: _buildLocalPip(),
            ),
            Positioned(
              top: 8.h,
              left: 16.w,
              right: 100.w,
              child: _buildTopInfo(),
            ),
            Positioned(
              bottom: 120.h,
              left: 0,
              right: 0,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: Row(
                  children: [
                    Expanded(child: buildCoinsWidget()),
                    if (widget.isTroat)
                      buildSettingsButton(context, _isCounselor),
                  ],
                ),
              ),
            ),
            _buildBottomBar(),
            if (_isLoading) _buildLoadingOverlay(),
          ],
        ),
      ),
    );
  }

  Widget buildCoinsWidget() {
    return CoinBalanceWidget(
      coinsLeft: _coinsLeft,
      estimatedMinutesLeft: _estimatedMinutesLeft,
      lowCoinsThreshold: LOW_COINS_THRESHOLD,
      isCounselor: _isCounselor,
    );
  }

  Widget _buildRemoteLayer() {
    final hasRemote = _remoteRenderer.srcObject != null;

    return Container(
      color: Colors.black,
      child: hasRemote
          ? RTCVideoView(
              _remoteRenderer,
              objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
            )
          : Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.person,
                    size: 72.w,
                    color: Colors.white54,
                  ),
                  SizedBox(height: 16.h),
                  CustomText(
                    text:
                        '${'Waiting for'.tr} ${widget.counselorName}...',
                    fontSize: FontConstants.font_16,
                    color: Colors.white70,
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildLocalPip() {
    // Avoid nested ClipRRect around RTCVideoView — it can leave a white
    // Texture on Android after the remote SurfaceView attaches.
    return Container(
      width: 110.w,
      height: 150.h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: primaryColor, width: 2),
        color: Colors.black,
      ),
      clipBehavior: Clip.hardEdge,
      child: _localRenderer.srcObject != null
          ? RTCVideoView(
              _localRenderer,
              key: ValueKey('local_pip_$_localPipGeneration'),
              mirror: true,
              objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
            )
          : ColoredBox(color: Colors.grey.shade800),
    );
  }

  Widget _buildTopInfo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomText(
          text: widget.counselorName,
          fontSize: FontConstants.font_18,
          weight: FontWeightConstants.bold,
          color: Colors.white,
        ),
        SizedBox(height: 4.h),
        CustomText(
          text: _formatDuration(_callDuration),
          fontSize: FontConstants.font_14,
          color: Colors.white70,
        ),
        if (_isWaitingForCounselorOffer)
          Padding(
            padding: EdgeInsets.only(top: 6.h),
            child: CustomText(
              text: 'Waiting for counselor to join the call...'.tr,
              fontSize: FontConstants.font_12,
              color: Colors.amber,
            ),
          )
        else if (_isJoined && _remoteUid == null)
          Padding(
            padding: EdgeInsets.only(top: 6.h),
            child: CustomText(
              text: 'Connecting...'.tr,
              fontSize: FontConstants.font_12,
              color: Colors.amber,
            ),
          ),
      ],
    );
  }

  Widget _buildBottomBar() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 28.h),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _circleBtn(
              icon: _isMuted ? Icons.mic_off : Icons.mic,
              bg: _isMuted ? Colors.red : Colors.white24,
              onTap: _toggleMute,
            ),
            _circleBtn(
              icon: _isCameraEnabled ? Icons.videocam : Icons.videocam_off,
              bg: _isCameraEnabled ? Colors.white24 : Colors.red,
              onTap: _toggleCamera,
            ),
            _circleBtn(
              icon: Icons.flip_camera_ios,
              bg: Colors.white24,
              onTap: _switchCamera,
            ),
            _circleBtn(
              icon:
                  _isSpeakerEnabled ? Icons.volume_up : Icons.volume_off,
              bg: Colors.white24,
              onTap: _toggleSpeaker,
            ),
            _circleBtn(
              icon: Icons.call_end,
              bg: Colors.red,
              onTap: _showEndCallConfirmation,
            ),
          ],
        ),
      ),
    );
  }

  Widget _circleBtn({
    required IconData icon,
    required Color bg,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 56.w,
        height: 56.w,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(icon, color: Colors.white, size: 26.w),
      ),
    );
  }

  Widget _buildLoadingOverlay() {
    return Container(
      color: Colors.black87,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
            UIHelper.verticalSpaceMd,
            CustomText(
              text: 'Connecting to call...'.tr,
              fontSize: FontConstants.font_16,
              weight: FontWeightConstants.medium,
              color: Colors.white,
            ),
          ],
        ),
      ),
    );
  }
}
