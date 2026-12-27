import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class WebRTCConfig {
  // STUN servers for NAT traversal
  static const List<Map<String, dynamic>> iceServers = [
    {'urls': 'stun:stun.l.google.com:19302'},
    {'urls': 'stun:stun1.l.google.com:19302'},
    {'urls': 'stun:stun2.l.google.com:19302'},
    {'urls': 'stun:stun3.l.google.com:19302'},
    {'urls': 'stun:stun4.l.google.com:19302'},
  ];

  /// Public TURN credential endpoint used when admin has no real TURN URI.
  /// (Static openrelay credentials are dead / sinkholed to 192.0.2.1.)
  static const String fallbackTurnCredentialUrl =
      'https://turn.elixir-webrtc.org/?service=turn&username=deepinheart';

  static List<Map<String, dynamic>>? _cachedFallbackTurn;
  static DateTime? _cachedFallbackTurnExpiresAt;

  /// Parse admin TURN config. Returns empty when the value is missing or is
  /// only an HTTPS API host (common misconfig for `webrtc_server_url`).
  static List<Map<String, dynamic>> getTurnServers(String? turnConfig) {
    if (turnConfig == null || turnConfig.isEmpty) {
      return [];
    }

    final trimmed = turnConfig.trim();
    if (!(trimmed.toLowerCase().startsWith('turn:') ||
        trimmed.toLowerCase().startsWith('turns:'))) {
      return [];
    }

    try {
      // Expected format: "turn:username:password@server:port"
      // Password may contain ':' — only split protocol/user once.
      final atIndex = trimmed.indexOf('@');
      if (atIndex <= 0 || atIndex >= trimmed.length - 1) {
        return [];
      }

      final authPart = trimmed.substring(0, atIndex);
      final serverPart = trimmed.substring(atIndex + 1);

      final schemeEnd = authPart.indexOf(':');
      if (schemeEnd <= 0) {
        return [];
      }
      final protocol = authPart.substring(0, schemeEnd);
      final userPass = authPart.substring(schemeEnd + 1);
      final userEnd = userPass.indexOf(':');
      if (userEnd <= 0 || userEnd >= userPass.length - 1) {
        return [];
      }

      final username = userPass.substring(0, userEnd);
      final password = userPass.substring(userEnd + 1);

      return [
        {
          'urls': '$protocol:$serverPart',
          'username': username,
          'credential': password,
        },
      ];
    } catch (e) {
      return [];
    }
  }

  /// Fetch short-lived public TURN credentials when admin TURN is absent.
  static Future<List<Map<String, dynamic>>> fetchFallbackTurnServers() async {
    final now = DateTime.now();
    if (_cachedFallbackTurn != null &&
        _cachedFallbackTurnExpiresAt != null &&
        now.isBefore(_cachedFallbackTurnExpiresAt!)) {
      return List<Map<String, dynamic>>.from(_cachedFallbackTurn!);
    }

    try {
      final response = await http
          .post(Uri.parse(fallbackTurnCredentialUrl))
          .timeout(const Duration(seconds: 6));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
          '⚠️ Fallback TURN credential HTTP ${response.statusCode}',
        );
        return [];
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map) return [];

      final username = decoded['username']?.toString();
      final password = decoded['password']?.toString();
      final uris = decoded['uris'];
      final ttlSeconds = int.tryParse('${decoded['ttl'] ?? 900}') ?? 900;

      if (username == null ||
          password == null ||
          uris is! List ||
          uris.isEmpty) {
        return [];
      }

      final servers = <Map<String, dynamic>>[];
      for (final uri in uris) {
        final url = uri?.toString() ?? '';
        if (url.isEmpty) continue;
        servers.add({
          'urls': url,
          'username': username,
          'credential': password,
        });
      }

      if (servers.isEmpty) return [];

      _cachedFallbackTurn = servers;
      // Refresh a bit before TTL ends.
      final keepFor = Duration(seconds: (ttlSeconds * 0.7).floor().clamp(60, 3600));
      _cachedFallbackTurnExpiresAt = now.add(keepFor);
      debugPrint('✅ Fallback TURN ready (${servers.length} uri(s))');
      return List<Map<String, dynamic>>.from(servers);
    } catch (e) {
      debugPrint('⚠️ Fallback TURN fetch failed: $e');
      return [];
    }
  }

  // Media constraints for video calls
  static const Map<String, dynamic> videoConstraints = {
    'mandatory': {
      'minWidth': '320',
      'minHeight': '240',
      'maxWidth': '1280',
      'maxHeight': '720',
    },
    'optional': [
      {'minFrameRate': 15},
      {'maxFrameRate': 30},
    ],
  };

  // Media constraints for voice calls
  static const Map<String, dynamic> audioConstraints = {
    'mandatory': {},
    'optional': [
      {'echoCancellation': true},
      {'noiseSuppression': true},
      {'autoGainControl': true},
    ],
  };

  /// Sync peer config (STUN + optional admin TURN). Prefer [resolvePeerConnectionConfig].
  static Map<String, dynamic> getPeerConnectionConfig(String? turnConfig) {
    return {
      'iceServers': [...iceServers, ...getTurnServers(turnConfig)],
      'iceCandidatePoolSize': 10,
      'bundlePolicy': 'max-bundle',
      'rtcpMuxPolicy': 'require',
    };
  }

  /// Async peer config with public TURN fallback when admin TURN is missing.
  static Future<Map<String, dynamic>> resolvePeerConnectionConfig(
    String? turnConfig,
  ) async {
    final adminTurn = getTurnServers(turnConfig);
    final turnServers = adminTurn.isNotEmpty
        ? adminTurn
        : await fetchFallbackTurnServers();

    return {
      'iceServers': [...iceServers, ...turnServers],
      'iceCandidatePoolSize': 10,
      'bundlePolicy': 'max-bundle',
      'rtcpMuxPolicy': 'require',
    };
  }

  // Default signaling server URL (can be overridden by backend settings)
  static const String defaultSignalingUrl = 'ws://localhost:8080';

  // Connection timeout settings
  static const Duration connectionTimeout = Duration(seconds: 30);
  static const Duration reconnectionDelay = Duration(seconds: 3);
  static const int maxReconnectionAttempts = 5;

  // Room and user management
  static String generateRoomId(String appointmentId) {
    return 'webrtc_room_$appointmentId';
  }

  static String generateUserId() {
    return DateTime.now().millisecondsSinceEpoch.toString();
  }

  // Media quality presets
  static Map<String, dynamic> getQualityPreset(String quality) {
    switch (quality.toLowerCase()) {
      case 'low':
        return {
          'width': {'min': 320, 'ideal': 320},
          'height': {'min': 240, 'ideal': 240},
          'frameRate': {'min': 15, 'ideal': 15},
        };
      case 'medium':
        return {
          'width': {'min': 640, 'ideal': 640},
          'height': {'min': 480, 'ideal': 480},
          'frameRate': {'min': 24, 'ideal': 24},
        };
      case 'high':
        return {
          'width': {'min': 1280, 'ideal': 1280},
          'height': {'min': 720, 'ideal': 720},
          'frameRate': {'min': 30, 'ideal': 30},
        };
      default:
        return getQualityPreset('medium');
    }
  }
}
