import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:deepinheart/services/counselor_waiting_notification_handler.dart';
import 'package:deepinheart/services/user_waiting_notification_handler.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Realtime join alerts so waiting dialogs show even when FCM fails.
///
/// Collection: `join_alerts` (Firestore DB id: `deepinheart`)
/// Counselor→user doc id: `{appointmentId}`
/// User→counselor doc id: `{appointmentId}_user_waiting`
abstract final class CounselorWaitingAlertService {
  static FirebaseFirestore get _firestore => FirebaseFirestore.instanceFor(
    app: Firebase.app(),
    databaseId: 'deepinheart',
  );

  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  static final Set<String> _shownAlertIds = <String>{};
  static int? _listeningUserId;
  static bool _listeningAsCounselor = false;

  /// Counselor side: publish that we are waiting for [userId] to join.
  static Future<void> publishWaiting({
    required int appointmentId,
    required int userId,
    required String counselorName,
  }) async {
    try {
      await _firestore.collection('join_alerts').doc('$appointmentId').set({
        'type': 'counselor_waiting',
        'appointment_id': appointmentId,
        'user_id': userId,
        'counselor_name': counselorName,
        'dismissed': false,
        'created_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      debugPrint(
        '✅ join_alerts published for appointment=$appointmentId user=$userId',
      );
    } catch (e) {
      debugPrint('❌ Failed to publish join_alerts: $e');
    }
  }

  /// User side: publish that we are waiting for [counselorId] to join.
  static Future<void> publishUserWaiting({
    required int appointmentId,
    required int counselorId,
    required String userName,
  }) async {
    try {
      await _firestore
          .collection('join_alerts')
          .doc('${appointmentId}_user_waiting')
          .set({
            'type': 'user_waiting',
            'appointment_id': appointmentId,
            'counselor_id': counselorId,
            'user_name': userName,
            'dismissed': false,
            'created_at': FieldValue.serverTimestamp(),
            'updated_at': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
      debugPrint(
        '✅ join_alerts user_waiting published appointment=$appointmentId counselor=$counselorId',
      );
    } catch (e) {
      debugPrint('❌ Failed to publish user_waiting join_alerts: $e');
    }
  }

  /// User side: listen for undismissed waiting alerts.
  static void startListening(int userId) {
    if (userId <= 0) return;
    if (!_listeningAsCounselor &&
        _listeningUserId == userId &&
        _subscription != null) {
      return;
    }

    stopListening();
    _listeningUserId = userId;
    _listeningAsCounselor = false;
    _shownAlertIds.clear();

    _subscription = _firestore
        .collection('join_alerts')
        .where('user_id', isEqualTo: userId)
        .snapshots()
        .listen(
          (snapshot) {
            for (final change in snapshot.docChanges) {
              if (change.type == DocumentChangeType.removed) continue;
              final data = change.doc.data();
              if (data == null) continue;
              if (data['dismissed'] == true) continue;
              if (data['type']?.toString() != 'counselor_waiting') continue;

              final docId = change.doc.id;
              if (_shownAlertIds.contains(docId)) continue;
              _shownAlertIds.add(docId);

              CounselorWaitingNotificationHandler.showWaitingAlert(
                counselorName: (data['counselor_name'] ?? '').toString(),
                appointmentId: int.tryParse(
                  '${data['appointment_id'] ?? docId}',
                ),
                alertDocId: docId,
              );
            }
          },
          onError: (Object e) {
            debugPrint('❌ join_alerts listen error: $e');
          },
        );

    debugPrint('👂 join_alerts listener started for user=$userId');
  }

  /// Counselor side: listen for undismissed user-waiting alerts.
  static void startListeningForCounselor(int counselorId) {
    if (counselorId <= 0) return;
    if (_listeningAsCounselor &&
        _listeningUserId == counselorId &&
        _subscription != null) {
      return;
    }

    stopListening();
    _listeningUserId = counselorId;
    _listeningAsCounselor = true;
    _shownAlertIds.clear();

    _subscription = _firestore
        .collection('join_alerts')
        .where('counselor_id', isEqualTo: counselorId)
        .snapshots()
        .listen(
          (snapshot) {
            for (final change in snapshot.docChanges) {
              if (change.type == DocumentChangeType.removed) continue;
              final data = change.doc.data();
              if (data == null) continue;
              if (data['dismissed'] == true) continue;
              if (data['type']?.toString() != 'user_waiting') continue;

              final docId = change.doc.id;
              if (_shownAlertIds.contains(docId)) continue;
              _shownAlertIds.add(docId);

              UserWaitingNotificationHandler.showWaitingAlert(
                userName: (data['user_name'] ?? '').toString(),
                appointmentId: int.tryParse(
                  '${data['appointment_id'] ?? docId}',
                ),
                alertDocId: docId,
              );
            }
          },
          onError: (Object e) {
            debugPrint('❌ join_alerts counselor listen error: $e');
          },
        );

    debugPrint(
      '👂 join_alerts listener started for counselor=$counselorId',
    );
  }

  static Future<void> dismissAlert(String? alertDocId) async {
    if (alertDocId == null || alertDocId.isEmpty) return;
    try {
      await _firestore.collection('join_alerts').doc(alertDocId).set({
        'dismissed': true,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('❌ Failed to dismiss join_alerts/$alertDocId: $e');
    }
  }

  static void stopListening() {
    _subscription?.cancel();
    _subscription = null;
    _listeningUserId = null;
    _listeningAsCounselor = false;
    _shownAlertIds.clear();
  }
}
