import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

/// Shared camera / microphone permission flow for Agora + WebRTC call screens.
class CallPermissions {
  /// Returns true when mic (and camera when [needCamera]) can be used.
  static Future<bool> request({required bool needCamera}) async {
    final permissions = <Permission>[
      Permission.microphone,
      if (needCamera) Permission.camera,
    ];

    final statuses = await permissions.request();
    final micOk = _isUsable(statuses[Permission.microphone]);
    final camOk = !needCamera || _isUsable(statuses[Permission.camera]);

    debugPrint(
      '🔐 CallPermissions mic=${statuses[Permission.microphone]} '
      'cam=${needCamera ? statuses[Permission.camera] : "n/a"}',
    );

    if (micOk && camOk) return true;

    // iOS: after "Don't Allow", only Settings can re-enable.
    final blocked = permissions.any((p) {
      final s = statuses[p];
      return s?.isPermanentlyDenied == true || s?.isRestricted == true;
    });
    if (blocked && (Platform.isIOS || Platform.isAndroid)) {
      await openAppSettings();
    }
    return false;
  }

  static bool _isUsable(PermissionStatus? status) {
    if (status == null) return false;
    return status.isGranted || status.isLimited || status.isProvisional;
  }
}
