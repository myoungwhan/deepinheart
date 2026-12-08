import 'package:deepinheart/config/api_endpoints.dart';
import 'package:deepinheart/config/webrtc_config.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:deepinheart/Controller/Viewmodel/setting_provider.dart';
import 'package:deepinheart/screens/calls/video_call_screen.dart';
import 'package:deepinheart/screens/calls/voice_call_screen.dart';
import 'package:deepinheart/screens/calls/webrtc_video_call_screen.dart';
import 'package:deepinheart/screens/calls/webrtc_voice_call_screen.dart';

enum CallEngine {
  agora,
  webrtc,
  webrtc_error
}

class CallEngineSelector {
  static Future<void> _showInvalidWebRtcServerDialog() async {
    final context = Get.context;
    if (context == null) return;

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: colorScheme.surface,
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: colorScheme.outlineVariant.withOpacity(0.6),
            ),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          title: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.link_off_rounded,
                  color: colorScheme.onErrorContainer,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Connection Configuration Error'.tr,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'The WebRTC media server URL is invalid. Please check the server URL in settings and try again.'.tr,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          actions: [
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colorScheme.primary,
                foregroundColor: colorScheme.onPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text('OK'.tr),
            ),
          ],
        );
      },
    );
  }

  /// Allowed hosts for HTTP(S) WebRTC "media server" URLs after migration.
  /// Signaling itself uses Firestore; this URL is an admin allowlist marker
  /// (or a TURN URI when it starts with `turn:`).
  static const Set<String> _knownApiHosts = {
    '8.213.156.13',
    'deepinheart.page.place',
    'deepinheart.app',
    'deepinheart.aijsonviewer.online',
    'deepinheart.savevidtool.com',
  };

  /// Returns true when [mediaServerUrl] is a usable WebRTC config after migrate.
  static bool _isAllowedWebRtcMediaServerUrl(String? mediaServerUrl) {
    if (mediaServerUrl == null || mediaServerUrl.trim().isEmpty) {
      return false;
    }

    final raw = mediaServerUrl.trim();

    // TURN credentials may live on a different host than the Laravel API.
    if (raw.toLowerCase().startsWith('turn:')) {
      return WebRTCConfig.getTurnServers(raw).isNotEmpty;
    }

    // Rewrite historical API hosts → current production origin, then compare.
    final rewritten = ApiEndPoints.fixApiUrl(raw);
    final mediaUri = Uri.tryParse(
      ApiEndPoints.normalizeMainUrl(rewritten) ?? rewritten,
    );
    final productionUri = Uri.tryParse(ApiEndPoints.productionmainUrl);
    if (mediaUri == null ||
        productionUri == null ||
        mediaUri.host.isEmpty ||
        productionUri.host.isEmpty) {
      return false;
    }

    final mediaHost = mediaUri.host.toLowerCase();
    final productionHost = productionUri.host.toLowerCase();
    if (mediaHost == productionHost) return true;

    // Still allow known DeepInHeart API hosts so a half-migrated
    // settings row does not hard-block calls.
    return _knownApiHosts.contains(mediaHost);
  }

  static CallEngine getCurrentEngine() {
    try {
      final settings = Provider.of<SettingProvider>(
        Get.context!,
        listen: false,
      ).settings;

      final callServiceType = settings?.callServiceType.toLowerCase() ?? 'agora';
      final mediaServerUrl = settings?.mediaServerUrl ?? '';
      debugPrint(
        '📞 call engine check: ${ApiEndPoints.productionmainUrl} <=> $mediaServerUrl (type=$callServiceType)',
      );
      if (callServiceType == 'webrtc' &&
          !_isAllowedWebRtcMediaServerUrl(mediaServerUrl)) {
        debugPrint('❌ WebRTC blocked: media server URL not allowed');
        return CallEngine.webrtc_error;
      }

      switch (callServiceType) {
        case 'webrtc':
          return CallEngine.webrtc;
        case 'agora':
        default:
          return CallEngine.agora;
      }
    } catch (e) {
      debugPrint('❌ Failed to get call engine, defaulting to Agora: $e');
      return CallEngine.agora;
    }
  }

  static Future<void> navigateToVideoCall({
    required String counselorName,
    required String channelName,
    required int userId,
    double counselorRate = 50.0,
    int? appointmentId,
    int? counselorId,
    String? counselorImage,
    bool isCounselor = false,
    bool isTroat = false,
  }) async {
    final engine = getCurrentEngine();
    
    debugPrint('🚀 Navigating to video call with engine: ${engine.name}');
    
    switch (engine) {
      case CallEngine.webrtc_error:
        await _showInvalidWebRtcServerDialog();
        break;
      case CallEngine.webrtc:
        await Get.to(
          () => WebRTCVideoCallScreen(
            counselorName: counselorName,
            channelName: channelName,
            userId: userId,
            counselorRate: counselorRate,
            appointmentId: appointmentId,
            counselorId: counselorId,
            counselorImage: counselorImage,
            isCounselor: isCounselor,
            isTroat: isTroat,
          ),
        );
        break;
        
      case CallEngine.agora:
      default:
        await Get.to(
          () => VideoCallScreen(
            counslername: counselorName,
            channelName: channelName,
            userId: userId,
            counselorRate: counselorRate,
            appointmentId: appointmentId,
            counselorId: counselorId,
            counselorImage: counselorImage,
            isCounsler: isCounselor,
            isTroat: isTroat,
          ),
        );
        break;
    }
  }

  static Future<void> navigateToVoiceCall({
    required String counselorName,
    required String channelName,
    required int userId,
    double counselorRate = 50.0,
    int? appointmentId,
    int? counselorId,
    String? counselorImage,
    bool isCounselor = false,
    bool isTroat = false,
  }) async {
    final engine = getCurrentEngine();
    
    debugPrint('🚀 Navigating to voice call with engine: ${engine.name}');
    
    switch (engine) {
      case CallEngine.webrtc_error:
        await _showInvalidWebRtcServerDialog();
        break;

      case CallEngine.webrtc:
        await Get.to(
          () => WebrtcVoiceCallScreen(
            counslername: counselorName,
            channelName: channelName,
            userId: userId,
            counselorRate: counselorRate,
            appointmentId: appointmentId,
            counselorId: counselorId,
            counselorImage: counselorImage,
            isCounselor: isCounselor,
            isTroat: isTroat,
          ),
        );
        break;
        
      case CallEngine.agora:
      default:
        // Same argument shape as VoiceCallScreen (see voice_call_screen.dart)
        await Get.to(
          () => VoiceCallScreen(
            counslername: counselorName,
            channelName: channelName,
            userId: userId,
            counselorRate: counselorRate,
            appointmentId: appointmentId,
            counselorId: counselorId,
            counselorImage: counselorImage,
            isCounselor: isCounselor,
            isTroat: isTroat,
          ),
        );
        break;
    }
  }

  static String getEngineDisplayName() {
    final engine = getCurrentEngine();
    switch (engine) {
      case CallEngine.webrtc:
        return 'WebRTC';
      case CallEngine.agora:
      default:
        return 'Agora';
    }
  }

  static bool isWebRTCEngine() {
    return getCurrentEngine() == CallEngine.webrtc;
  }

  static bool isAgoraEngine() {
    return getCurrentEngine() == CallEngine.agora;
  }
}
