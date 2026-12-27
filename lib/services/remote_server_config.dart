import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Loads production API / site origin from Firestore so domain moves
/// do not require an app release hardcode change.
///
/// Firestore path (named DB `deepinheart`):
/// `settings/{anyDoc}.server_url` → e.g. `http://deepinheart.page.place`
class RemoteServerConfig {
  static const String prefsKey = 'remote_server_url';
  static const String firestoreDatabaseId = 'deepinheart';
  static const String settingsCollection = 'settings';
  static const String serverUrlField = 'server_url';

  /// Fallback used before Firestore/cache are available.
  static const String fallbackUrl = ApiEndPoints.defaultProductionMainUrl;

  static FirebaseFirestore get _firestore => FirebaseFirestore.instanceFor(
        app: Firebase.app(),
        databaseId: firestoreDatabaseId,
      );

  /// Apply cached URL immediately, then refresh from Firestore.
  /// Safe to call once after [Firebase.initializeApp].
  static Future<void> initialize() async {
    await applyCachedUrl();
    await refreshFromFirestore();
  }

  static Future<void> applyCachedUrl() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString(prefsKey);
      if (cached != null && cached.trim().isNotEmpty) {
        ApiEndPoints.applyProductionMainUrl(cached);
        debugPrint('🌐 Using cached server URL: ${ApiEndPoints.productionmainUrl}');
      } else {
        ApiEndPoints.applyProductionMainUrl(fallbackUrl);
      }
    } catch (e) {
      ApiEndPoints.applyProductionMainUrl(fallbackUrl);
      debugPrint('⚠️ Failed to read cached server URL: $e');
    }
  }

  static Future<bool> refreshFromFirestore() async {
    try {
      final snap = await _firestore
          .collection(settingsCollection)
          .limit(1)
          .get()
          .timeout(const Duration(seconds: 8));

      if (snap.docs.isEmpty) {
        debugPrint('⚠️ Firestore settings empty — keeping ${ApiEndPoints.productionmainUrl}');
        return false;
      }

      final raw = snap.docs.first.data()[serverUrlField]?.toString() ?? '';
      final normalized = ApiEndPoints.normalizeMainUrl(raw);
      if (normalized == null) {
        debugPrint('⚠️ Invalid Firestore server_url: "$raw"');
        return false;
      }

      ApiEndPoints.applyProductionMainUrl(normalized);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, normalized);

      debugPrint('✅ Server URL from Firestore: $normalized');
      return true;
    } catch (e) {
      debugPrint('⚠️ Firestore server URL fetch failed: $e');
      return false;
    }
  }
}
