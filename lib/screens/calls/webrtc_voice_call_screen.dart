import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:deepinheart/config/webrtc_config.dart';
import 'package:deepinheart/Controller/Viewmodel/setting_provider.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/screens/calls/video_call_screen.dart';
import 'package:deepinheart/screens/calls/widgets/coin_balance_widget.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart' hide navigator;
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:deepinheart/screens/calls/widgets/call_rating_dialog.dart';
import 'package:deepinheart/services/call_permissions.dart';
import 'package:deepinheart/services/call_state_manager.dart';
import 'package:deepinheart/services/consult_now_coin_ui.dart';
import 'package:deepinheart/utils/coin_balance_helper.dart';

class WebrtcVoiceCallScreen extends StatefulWidget {
  final String counslername;
  final String channelName;
  final int userId;
  final double counselorRate;
  final int? appointmentId;
  final int? counselorId;
  final String? counselorImage;
  final bool isCounselor;
  final bool isTroat;

  WebrtcVoiceCallScreen({
    Key? key,
    required this.counslername,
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
  State<WebrtcVoiceCallScreen> createState() => _WebrtcVoiceCallScreenState();
}

class _WebrtcVoiceCallScreenState extends State<WebrtcVoiceCallScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const int _firestoreMaxRetries = 5;
  static const Duration _firestoreInitialBackoff = Duration(milliseconds: 700);

  // WebRTC
  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  bool _isCaller = false;
  bool _remoteDescriptionSet = false;

  // Firestore signaling - using named database 'deepinheart'
  final FirebaseFirestore _firestore = FirebaseFirestore.instanceFor(
    app: Firebase.app(),
    databaseId: 'deepinheart',
  );
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      _callDocSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _candidatesSubscription;

  // Call state
  bool _isJoined = false;
  bool _isMuted = false;
  bool _isSpeakerEnabled = true;
  bool _isLoading = true;
  int? _remoteUid;
  bool _remotePeerHadJoined = false;
  Timer? _callTimer;
  Timer? _coinDeductionTimer;
  Timer? _coinUpdateApiTimer;
  Duration _callDuration = Duration.zero;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  // Coins and time tracking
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

  String _appointmentType = "";

  /// User is locally ready but still waiting for counselor's Firestore offer.
  bool _isWaitingForCounselorOffer = false;

  /// True after the Firestore call room exists (offer set or answer written).
  /// Gates ICE candidate writes so we never write under a missing parent doc.
  bool _signalingRoomReady = false;

  /// ICE gathered before the call doc exists — flushed once room is ready.
  final List<RTCIceCandidate> _pendingIceCandidates = [];

  // Reconnection
  bool _isReconnecting = false;
  Timer? _reconnectTimer;

  // End-call guard flags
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

    debugPrint('💰 Counselor Rate: $coinsPerMinute coins/minute');
    debugPrint(
      '💰 Per Second Rate: ${coinsPerSecond.toStringAsFixed(3)} coins/second',
    );

    _initAnimations();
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
    debugPrint('📱 App lifecycle state changed: $state');

    switch (state) {
      case AppLifecycleState.resumed:
        debugPrint('📱 App resumed - call continues');
        CallStateManager.clearCallState();
        break;
      case AppLifecycleState.paused:
        debugPrint('📱 App paused - saving call state');
        _saveCurrentCallState();
        break;
      case AppLifecycleState.inactive:
        debugPrint('📱 App inactive - call continues');
        break;
      case AppLifecycleState.detached:
        debugPrint('📱 App detached - saving call state for rejoin');
        _saveCurrentCallState();
        break;
      case AppLifecycleState.hidden:
        debugPrint('📱 App hidden - saving call state');
        _saveCurrentCallState();
        break;
    }
  }

  void _saveCurrentCallState() {
    if (!_isJoined || _remoteUid == null) return;

    CallStateManager.saveCallState(
      callType: 'voice',
      channelName: widget.channelName,
      counselorName: widget.counslername,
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

  void _initAnimations() {
    _pulseController = AnimationController(
      duration: Duration(seconds: 2),
      vsync: this,
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.2).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _pulseController.repeat(reverse: true);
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
      _pulseController.dispose();

      await _callDocSubscription?.cancel();
      _callDocSubscription = null;
      await _candidatesSubscription?.cancel();
      _candidatesSubscription = null;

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
    } catch (e) {
      debugPrint('Error during dispose: $e');
    }
  }

  // ─── Coin & Call Initialization ────────────────────────────────────

  Future<void> _initializeCoinsAndCall() async {
    try {
      final userViewModel = Provider.of<UserViewModel>(context, listen: false);

      _isCounselor = widget.isCounselor;
      debugPrint('👨‍⚕️ User is counselor: $_isCounselor');
      setState(() {});

      await fetchAppointmentType();
      debugPrint('📋 Appointment type: $_appointmentType');

      if (!_isCounselor && userViewModel.userModel != null) {
        final user = userViewModel.userModel;
        if (user != null && user.data.coins != null) {
          setState(() {
            _coinsLeft = user.data.coins!.toDouble();
            _initialCoins = user.data.coins!;
            _estimatedMinutesLeft = (_coinsLeft / coinsPerMinute).floor();
            _isInitialized = true;
          });

          debugPrint('💰 Initial coins: $_coinsLeft');
          debugPrint('⏱️ Estimated time: $_estimatedMinutesLeft minutes');

          if (CoinBalanceHelper.shouldBillSessionLive(_appointmentType) &&
              _coinsLeft < coinsPerMinute) {
            _showInsufficientCoinsDialog();
            return;
          }
        } else {
          debugPrint('❌ User model is null or coins not available');
          setState(() {
            _coinsLeft = 1000.0;
            _initialCoins = 1000;
            _estimatedMinutesLeft = (_coinsLeft / coinsPerMinute).floor();
            _isInitialized = true;
          });
        }
      } else if (_isCounselor) {
        debugPrint('👨‍⚕️ Counselor joining call - no coin deduction');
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
          debugPrint('📋 Fetched appointment type: $_appointmentType');
          return appointmentData;
        }
      }
      return null;
    } catch (e) {
      debugPrint('❌ Error fetching appointment type: $e');
      return null;
    }
  }

  // ─── WebRTC Initialization ─────────────────────────────────────────

  Future<void> _initWebRTC() async {
    try {
      setState(() {
        _isLoading = true;
      });

      bool permissionsGranted = await _requestPermissions();
      if (!permissionsGranted) {
        setState(() {
          _isLoading = false;
        });
        Get.snackbar(
          'Permission Required'.tr,
          'Microphone permission is required for voice calls'.tr,
          backgroundColor: Colors.orange,
          colorText: Colors.white,
          duration: Duration(seconds: 5),
          snackPosition: SnackPosition.TOP,
          margin: EdgeInsets.all(20),
          borderRadius: 10,
          icon: Icon(Icons.mic_off, color: Colors.white),
          shouldIconPulse: true,
        );
        return;
      }

      // Get local audio stream
      try {
        _localStream = await navigator.mediaDevices.getUserMedia({
          'audio': true,
          'video': false,
        });
      } catch (e) {
        debugPrint('❌ Failed to get microphone stream: $e');
        if (mounted) {
          setState(() => _isLoading = false);
          Get.snackbar(
            'Microphone Error'.tr,
            'Failed to access microphone. Please check your device settings.'
                .tr,
            backgroundColor: Colors.red,
            colorText: Colors.white,
            duration: Duration(seconds: 5),
            snackPosition: SnackPosition.TOP,
          );
        }
        return;
      }

      // Create peer connection
      _peerConnection = await createPeerConnection(await _resolveRtcConfig());

      // Add local audio tracks before creating offer/answer
      _localStream!.getTracks().forEach((track) {
        _peerConnection!.addTrack(track, _localStream!);
      });

      // Set up WebRTC event handlers
      _setupPeerConnectionHandlers();

      // Local media ready — dismiss full-screen connecting overlay.
      if (mounted) {
        setState(() {
          _isJoined = true;
          _isLoading = false;
        });
      }

      // Enable speaker by default for voice calls
      try {
        await Helper.setSpeakerphoneOn(_isSpeakerEnabled);
      } catch (e) {
        debugPrint('⚠️ Could not set speakerphone: $e');
      }

      // Set up Firestore signaling (creates offer or answer)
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
          'ℹ️ Ignoring Firestore not-found during user voice wait: $e',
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
          'Failed to initialize voice call: ${e.toString()}'.tr,
          backgroundColor: Colors.red,
          colorText: Colors.white,
          duration: Duration(seconds: 5),
          snackPosition: SnackPosition.TOP,
          margin: EdgeInsets.all(20),
          borderRadius: 10,
          icon: Icon(Icons.error_outline, color: Colors.white),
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
      debugPrint('🌐 ICE connection state: $state');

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
        case RTCIceConnectionState.RTCIceConnectionStateClosed:
          break;
        default:
          break;
      }
    };

    _peerConnection!.onIceGatheringState = (RTCIceGatheringState state) {
      debugPrint('🧊 ICE gathering state: $state');
    };

    _peerConnection!.onTrack = (RTCTrackEvent event) {
      debugPrint('🔊 Remote track received: ${event.track.kind}');
    };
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

  // ─── Firestore Signaling ───────────────────────────────────────────

  Future<void> _setupFirestoreSignaling() async {
    final callDoc = _firestore.collection('calls').doc(widget.channelName);
    debugPrint(
      '📞 Voice join channel=${widget.channelName} '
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
        if (!mounted || _isDisposed || softRemindShown || completer.isCompleted) {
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
  }

  Future<void> _createCallOffer(
    DocumentReference<Map<String, dynamic>> callDoc,
  ) async {
    final offer = await _peerConnection!.createOffer({
      'offerToReceiveAudio': true,
      'offerToReceiveVideo': false,
    });
    await _peerConnection!.setLocalDescription(offer);

    await _retryFirestoreOperation(
      operationName: 'store call offer',
      operation: () => callDoc.set({
        'offer': {'type': offer.type, 'sdp': offer.sdp},
        'status': 'waiting',
        'callerUid': widget.userId,
        'createdAt': FieldValue.serverTimestamp(),
      }),
    );

    _markSignalingRoomReadyAndFlushIce();
    debugPrint('📤 Offer created and stored in Firestore');

    // Listen for answer and status changes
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

    // Listen for callee ICE candidates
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
      debugPrint('📤 Answer created and stored in Firestore');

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

      // Listen for caller ICE candidates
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
      debugPrint('✅ Remote answer set');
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
      debugPrint('🧹 Stale call document cleaned up');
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
          '⚠️ Firestore transient failure while trying to $operationName '
          '(attempt $attempt/$_firestoreMaxRetries). Retrying in '
          '${delay.inMilliseconds}ms...',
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

  // ─── Peer Connection State Handlers ────────────────────────────────

  void _onPeerConnected() {
    if (!mounted || _hasHandledSessionEnd) return;

    _isReconnecting = false;
    _reconnectTimer?.cancel();

    if (_remoteUid == null) {
      setState(() {
        _remoteUid = 1;
        _remotePeerHadJoined = true;
      });

      _startCallTimer();

      if (_isCounselor) {
        if (CoinBalanceHelper.shouldBillSessionLive(_appointmentType)) {
          debugPrint('👨‍⚕️ Counselor: sending start_time API');
          _sendStartTimeApi();
        }
      } else {
        if (CoinBalanceHelper.shouldBillSessionLive(_appointmentType)) {
          debugPrint('💰 USER: starting real-time coin deduction');
          _startCoinDeduction();
          _startCoinUpdateApiTimer();
        } else {
          debugPrint(
            '📅 USER: skipping live coin deduction for type=$_appointmentType',
          );
        }
      }
    }
  }

  void _onPeerTemporarilyDisconnected() {
    if (!mounted || _hasHandledSessionEnd) return;

    debugPrint('⚠️ Peer disconnected, waiting for auto-recovery...');
    _isReconnecting = true;

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: 30), () {
      if (mounted && _isReconnecting && !_hasHandledSessionEnd) {
        debugPrint('❌ Peer did not recover within 30 seconds');
        _onPeerConnectionFailed();
      }
    });
  }

  void _onPeerConnectionFailed() {
    if (!mounted || _hasHandledSessionEnd) return;

    debugPrint('❌ Peer connection failed');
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
        duration: Duration(seconds: 5),
        snackPosition: SnackPosition.TOP,
        margin: EdgeInsets.all(20),
        borderRadius: 10,
        icon: Icon(Icons.wifi_off, color: Colors.white),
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

    debugPrint('📞 Remote user ended the call');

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

  // ─── Permissions ───────────────────────────────────────────────────

  Future<bool> _requestPermissions() =>
      CallPermissions.request(needCamera: false);

  // ─── Call Timer ────────────────────────────────────────────────────

  void _startCallTimer() {
    if (_callTimer == null || !_callTimer!.isActive) {
      debugPrint('⏱️ Starting call timer - Remote user connected');

      _callTimer = Timer.periodic(Duration(seconds: 1), (timer) {
        if (mounted) {
          setState(() {
            _callDuration = Duration(seconds: _callDuration.inSeconds + 1);
          });
        }
      });
    }
  }

  void _stopCallTimer() {
    debugPrint('⏱️ Stopping call timer');
    _callTimer?.cancel();
    _callTimer = null;
  }

  // ─── Coin Deduction ────────────────────────────────────────────────

  void _startCoinDeduction() {
    if (_isCounselor) {
      debugPrint('💰 Skipping coin deduction - User is counselor');
      return;
    }

    if (_coinDeductionTimer == null || !_coinDeductionTimer!.isActive) {
      debugPrint('💰 Starting minute-bucket coin deduction - Remote user connected');
      _coinBillingStartedAt = DateTime.now();
      _applyMinuteBucketCoins();

      _coinDeductionTimer = Timer.periodic(Duration(seconds: 1), (timer) {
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
            debugPrint(
              '⚠️ Less than 1 minute remaining - showing final warning',
            );
            _showLessMinuteWarning();
          }

          if (_coinsLeft <= 0 || _coinsLeft < coinsPerMinute) {
            debugPrint('❌ Coins depleted - ending call immediately');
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
      debugPrint(
        '💰 Coins: ${_coinsLeft.toStringAsFixed(0)} | charged ${ConsultNowCoinUi.minutesCharged(elapsedSeconds)} min | ⏱️ Time left: $_estimatedMinutesLeft min',
      );
    });
  }

  void _stopCoinDeduction() {
    debugPrint('💰 Stopping coin deduction');
    _coinDeductionTimer?.cancel();
    _coinDeductionTimer = null;
  }

  // ─── Coin Update API Timer ─────────────────────────────────────────

  void _startCoinUpdateApiTimer() {
    if (_isCounselor || widget.appointmentId == null) {
      debugPrint(
        'Coin update API timer not started: ${_isCounselor ? "user is counselor" : "no appointment ID"}',
      );
      return;
    }

    debugPrint('🔄 Starting coin update API timer - every 1 minute');

    _coinUpdateApiTimer = Timer.periodic(Duration(minutes: 1), (timer) async {
      if (mounted && _isJoined && _remoteUid != null) {
        // await _callCoinUpdateApi();
      }
    });
  }

  void _stopCoinUpdateApiTimer() {
    debugPrint('🔄 Stopping coin update API timer');
    _coinUpdateApiTimer?.cancel();
    _coinUpdateApiTimer = null;
  }

  // ignore: unused_element
  Future<void> _callCoinUpdateApi() async {
    if (widget.appointmentId == null) return;

    try {
      final userViewModel = Provider.of<UserViewModel>(context, listen: false);
      final token = userViewModel.userModel?.data.token;

      if (token == null || token.isEmpty) {
        debugPrint('❌ Coin update API: No token available');
        return;
      }

      debugPrint(
        '🔄 Calling coin update API for appointment: ${widget.appointmentId}',
      );

      final response = await http.post(
        Uri.parse(ApiEndPoints.COIN_UPDATE),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'appointment_id': widget.appointmentId}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        debugPrint('✅ Coin update API success: ${data.toString()}');

        debugPrint('🔄 Refreshing user data to update coin balance...');
        await Provider.of<UserViewModel>(
          context,
          listen: false,
        ).fetchUserData();
        debugPrint('✅ User data refreshed successfully');

        if (mounted && userViewModel.userModel != null) {
          final updatedCoins =
              userViewModel.userModel!.data.coins?.toDouble() ?? _coinsLeft;
          if (updatedCoins != _coinsLeft) {
            setState(() {
              _coinsLeft = updatedCoins;
              _estimatedMinutesLeft = (_coinsLeft / coinsPerMinute).floor();
            });
            debugPrint('💰 Coins updated in UI: $_coinsLeft');
          }
        }
      } else {
        debugPrint(
          '❌ Coin update API failed: ${response.statusCode} - ${response.body}',
        );
      }
    } catch (e) {
      debugPrint('❌ Error calling coin update API: $e');
    }
  }

  // ─── Start / End Time APIs ─────────────────────────────────────────

  Future<void> _sendStartTimeApi() async {
    if (!_isCounselor) return;
    if (!CoinBalanceHelper.shouldBillSessionLive(_appointmentType)) return;
    if (widget.appointmentId == null) return;

    try {
      final userViewModel = Provider.of<UserViewModel>(context, listen: false);
      final token = userViewModel.userModel?.data.token;

      if (token == null || token.isEmpty) {
        debugPrint('❌ Start time API: No token available');
        return;
      }

      final now = DateTime.now();
      final startTime =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';

      debugPrint(
        '🕐 Sending start_time API for appointment: ${widget.appointmentId}',
      );

      final request = http.MultipartRequest(
        'POST',
        Uri.parse(ApiEndPoints.UPDATE_TIME),
      );

      request.headers['Authorization'] = 'Bearer $token';
      request.fields['appointment_id'] = widget.appointmentId.toString();
      request.fields['start_time'] = startTime;

      final response = await request.send();
      final responseBody = await response.stream.bytesToString();

      if (response.statusCode == 200) {
        debugPrint('✅ Start time API success: $responseBody');
      } else {
        debugPrint(
          '❌ Start time API failed: ${response.statusCode} - $responseBody',
        );
      }
    } catch (e) {
      debugPrint('❌ Error sending start_time API: $e');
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

      if (token == null || token.isEmpty) {
        debugPrint('❌ End time API: No token available');
        return;
      }

      final now = DateTime.now();
      final endTime =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';

      if (endTime.isEmpty || endTime.length < 5) {
        debugPrint('❌ Invalid end_time format: "$endTime"');
        return;
      }

      final coinsDeducted = (_initialCoins - _coinsLeft).toStringAsFixed(2);
      final durationInMinutes = _callDuration.inSeconds / 60.0;
      final coinsBasedOnDuration =
          (durationInMinutes * coinsPerMinute).toInt().toString();

      debugPrint('═══════════════════════════════════════');
      debugPrint('🕐 Sending end_time API');
      debugPrint('   Appointment ID: ${widget.appointmentId}');
      debugPrint('   End time: "$endTime"');
      debugPrint('   Call duration: ${_formatDuration(_callDuration)}');
      debugPrint('   Coins deducted (from balance): $coinsDeducted');
      debugPrint('   Coins deducted (from duration): $coinsBasedOnDuration');
      debugPrint('═══════════════════════════════════════');

      final request = http.MultipartRequest(
        'POST',
        Uri.parse(ApiEndPoints.UPDATE_TIME),
      );

      request.headers['Authorization'] = 'Bearer $token';
      request.fields['appointment_id'] = widget.appointmentId.toString();
      request.fields['end_time'] = endTime;
      request.fields['duration_seconds'] = _callDuration.inSeconds.toString();
      request.fields['coins'] = coinsBasedOnDuration;

      final response = await request.send();
      final responseBody = await response.stream.bytesToString();

      if (response.statusCode == 200) {
        debugPrint('✅ End time API success: $responseBody');
      } else {
        debugPrint(
          '❌ End time API failed: ${response.statusCode} - $responseBody',
        );
      }
    } catch (e) {
      debugPrint('❌ Error sending end_time API: $e');
    }
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    String twoDigitMinutes = twoDigits(duration.inMinutes.remainder(60));
    String twoDigitSeconds = twoDigits(duration.inSeconds.remainder(60));
    return "${twoDigits(duration.inHours)}:$twoDigitMinutes:$twoDigitSeconds";
  }

  // ─── Call Controls ─────────────────────────────────────────────────

  Future<void> _toggleMute() async {
    setState(() {
      _isMuted = !_isMuted;
    });
    _localStream?.getAudioTracks().forEach((track) {
      track.enabled = !_isMuted;
    });
  }

  Future<void> _toggleSpeaker() async {
    setState(() {
      _isSpeakerEnabled = !_isSpeakerEnabled;
    });
    try {
      await Helper.setSpeakerphoneOn(_isSpeakerEnabled);
    } catch (e) {
      debugPrint('⚠️ Could not toggle speakerphone: $e');
    }
  }

  Future<void> _endCall({bool showRating = true}) async {
    if (_isEndingCall) return;
    _isEndingCall = true;

    await CallStateManager.clearCallState();

    // Mark call as ended in Firestore so the other party is notified
    try {
      await _firestore.collection('calls').doc(widget.channelName).update({
        'status': 'ended',
      });
    } catch (e) {
      debugPrint('Error updating call status in Firestore: $e');
    }

    // Only bill / complete / rate if the counselor actually joined (peer connected).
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
        final counselorName = widget.counslername;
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
      // Counselor hangup: settle on server so revenue is not left at ₩0.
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
    if (widget.appointmentId == null || widget.counselorId == null) {
      debugPrint(
        '⚠️ Missing appointment_id or counselor_id for complete-appointment API',
      );
      return;
    }
    final appointmentData = await fetchAppointmentType();
    if (appointmentData == null) return;
    if (appointmentData['counselor_status'].toString().toLowerCase() ==
        'pending') {
      Navigator.of(context).pop();
      debugPrint('❌ Counselor is pending');
      return;
    }

    try {
      final userViewModel = Provider.of<UserViewModel>(context, listen: false);
      final token = userViewModel.userModel?.data.token;

      if (token == null || token.isEmpty) {
        debugPrint('❌ Complete appointment API: No token available');
        return;
      }

      debugPrint('═══════════════════════════════════════');
      debugPrint('📤 USER: Calling complete-appointment API...');
      debugPrint('   Appointment ID: ${widget.appointmentId}');
      debugPrint('   Counselor ID: ${widget.counselorId}');
      debugPrint('═══════════════════════════════════════');

      final response = await http.post(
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

      debugPrint(
        '📤 Complete appointment response: ${response.statusCode}',
      );
      debugPrint('📤 Complete appointment body: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        debugPrint(
          '✅ Complete appointment API success: ${data.toString()}',
        );
      } else {
        debugPrint(
          '❌ Complete appointment API failed: ${response.statusCode} - ${response.body}',
        );
      }
    } catch (e) {
      debugPrint('❌ Error calling complete-appointment API: $e');
    }
  }

  // ─── UI ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Container(
              width: double.infinity,
              height: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    primaryColor.withOpacity(0.8),
                    primaryColor.withOpacity(0.6),
                    Colors.black,
                  ],
                ),
              ),
            ),
            _buildMainContent(),
            Positioned(
              bottom: 120.h,
              child: Container(
                width: Get.width,
                padding: EdgeInsets.symmetric(
                  horizontal: 20.w,
                  vertical: 10.h,
                ),
                child: Row(
                  children: [
                    buildCoinsWidget(),
                    Spacer(),
                    widget.isTroat
                        ? buildSettingsButton(context, _isCounselor)
                        : SizedBox.shrink(),
                  ],
                ),
              ),
            ),
            _buildBottomControls(),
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

  Widget _buildMainContent() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedBuilder(
            animation: _pulseAnimation,
            builder: (context, child) {
              return Transform.scale(
                scale: _pulseAnimation.value,
                child: Container(
                  width: 200.w,
                  height: 200.w,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withOpacity(0.3),
                      width: 4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.white.withOpacity(0.2),
                        blurRadius: 20,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: CircleAvatar(
                    radius: 100.w,
                    backgroundColor: Colors.white.withOpacity(0.1),
                    child:
                        Icon(Icons.person, size: 100.w, color: Colors.white),
                  ),
                ),
              );
            },
          ),
          UIHelper.verticalSpaceMd,
          CustomText(
            text: widget.counslername,
            fontSize: FontConstants.font_28,
            weight: FontWeightConstants.bold,
            color: Colors.white,
          ),
          UIHelper.verticalSpaceMd,
          if (_isJoined && _remoteUid != null)
            CustomText(
              text: "Connected".tr,
              fontSize: FontConstants.font_16,
              weight: FontWeightConstants.medium,
              color: Colors.white70,
            )
          else if (_isWaitingForCounselorOffer)
            CustomText(
              text: "Waiting for counselor to join the call...".tr,
              fontSize: FontConstants.font_16,
              weight: FontWeightConstants.medium,
              color: Colors.white70,
            )
          else if (_isJoined)
            CustomText(
              text:
                  "${'Waiting for'.tr} ${widget.counslername} ${'to join...'.tr}",
              fontSize: FontConstants.font_16,
              weight: FontWeightConstants.medium,
              color: Colors.white70,
            )
          else
            CustomText(
              text: "Connecting...".tr,
              fontSize: FontConstants.font_16,
              weight: FontWeightConstants.medium,
              color: Colors.white70,
            ),
          UIHelper.verticalSpaceMd,
          if (_isJoined)
            CustomText(
              text: _formatDuration(_callDuration),
              fontSize: FontConstants.font_18,
              weight: FontWeightConstants.bold,
              color: Colors.white,
            ),
        ],
      ),
    );
  }

  Widget _buildBottomControls() {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 40.w, vertical: 40.h),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildControlButton(
              icon: _isMuted ? Icons.mic_off : Icons.mic,
              isActive: !_isMuted,
              onTap: _toggleMute,
            ),
            _buildControlButton(
              icon: _isSpeakerEnabled ? Icons.volume_up : Icons.volume_off,
              isActive: _isSpeakerEnabled,
              onTap: _toggleSpeaker,
            ),
            _buildControlButton(
              icon: Icons.call_end,
              isActive: false,
              backgroundColor: Colors.red,
              onTap: _showEndCallConfirmation,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
    Color? backgroundColor,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 70.w,
        height: 70.w,
        decoration: BoxDecoration(
          color: backgroundColor ??
              (isActive ? Colors.white : Colors.white.withOpacity(0.3)),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 10,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Icon(
          icon,
          color: backgroundColor != null
              ? Colors.white
              : (isActive ? Colors.black : Colors.white),
          size: 32.w,
        ),
      ),
    );
  }

  // ─── Dialogs ───────────────────────────────────────────────────────

  void _showEndCallConfirmation() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        title: CustomText(
          text: "End Call?".tr,
          fontSize: FontConstants.font_18,
          weight: FontWeightConstants.bold,
          color: context.themed(Colors.black87, Colors.white),
        ),
        content: CustomText(
          text: "Are you sure you want to end this call?".tr,
          fontSize: FontConstants.font_14,
          weight: FontWeightConstants.regular,
          color: context.textSecondaryColor(Colors.black54),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: CustomText(
              text: "Cancel".tr,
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
              text: "End Call".tr,
              fontSize: FontConstants.font_14,
              weight: FontWeightConstants.bold,
              color: Colors.red,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingOverlay() {
    return Container(
      color: Colors.black.withOpacity(0.8),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
            UIHelper.verticalSpaceMd,
            CustomText(
              text: "Connecting to call...".tr,
              fontSize: FontConstants.font_16,
              weight: FontWeightConstants.medium,
              color: Colors.white,
            ),
          ],
        ),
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
        title: Row(
          children: [
            Icon(Icons.warning, color: Colors.orange, size: 28.w),
            SizedBox(width: 10.w),
            Expanded(
              child: CustomText(
                text: "Insufficient Coins".tr,
                fontSize: FontConstants.font_18,
                weight: FontWeightConstants.bold,
                color: context.themed(Colors.black87, Colors.white),
              ),
            ),
          ],
        ),
        content: CustomText(
          text:
              "You don't have enough coins for this call. Please recharge.".tr,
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
              text: "Go Back".tr,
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
      final counselorName = widget.counslername;
      final counselorImage = widget.counselorImage;
      final callDuration = _callDuration;

      final bool counselorAcceptedCall = _remotePeerHadJoined;

      if (counselorAcceptedCall) {
        // Settle coins via end_time before complete — otherwise Completed shows ₩0.
        await _sendEndTimeApi();
        await _completeAppointmentApi();
      }

      // Mark call as ended in Firestore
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
        await Future.delayed(Duration(milliseconds: 600));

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

    // Mark call as ended in Firestore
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
      duration: Duration(seconds: 5),
      margin: EdgeInsets.all(20),
      borderRadius: 10,
      icon: Icon(Icons.warning_amber, color: Colors.white),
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
      duration: Duration(seconds: 10),
      margin: EdgeInsets.all(20),
      borderRadius: 10,
      icon: Icon(Icons.timer_off, color: Colors.white),
      shouldIconPulse: true,
      isDismissible: false,
    );
  }
}
