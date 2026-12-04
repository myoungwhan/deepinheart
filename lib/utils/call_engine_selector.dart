import 'package:deepinheart/config/api_endpoints.dart';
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

  /// Returns true when [mediaServerUrl] points at the same host as the app API origin.
  static bool _isAllowedWebRtcMediaServerUrl(String? mediaServerUrl) {
    if (mediaServerUrl == null || mediaServerUrl.trim().isEmpty) {
      return false;
    }

    final mediaUri = Uri.tryParse(mediaServerUrl.trim());
    final productionUri = Uri.tryParse(ApiEndPoints.productionmainUrl);
    if (mediaUri == null ||
        productionUri == null ||
        mediaUri.host.isEmpty ||
        productionUri.host.isEmpty) {
      return false;
    }

    return mediaUri.host.toLowerCase() == productionUri.host.toLowerCase();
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
        '${ApiEndPoints.productionmainUrl} <=> $mediaServerUrl',
      );
      if (callServiceType == 'webrtc' &&
          !_isAllowedWebRtcMediaServerUrl(mediaServerUrl)) {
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
