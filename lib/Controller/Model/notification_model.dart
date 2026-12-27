import 'package:deepinheart/services/kst_date_time_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class NotificationResponse {
  final bool success;
  final String message;
  final List<NotificationItem> data;

  NotificationResponse({
    required this.success,
    required this.message,
    required this.data,
  });

  factory NotificationResponse.fromJson(Map<String, dynamic> json) {
    final raw = json['data'];
    List<dynamic> list = const [];
    if (raw is List) {
      list = raw;
    } else if (raw is Map && raw['data'] is List) {
      // Nested Resource wrap: { data: { data: [...] } }
      list = raw['data'] as List<dynamic>;
    }

    return NotificationResponse(
      success: json['success'] == true || json['success'] == 1,
      message: json['message']?.toString() ?? '',
      data: list
          .whereType<Map>()
          .map((x) => NotificationItem.fromJson(Map<String, dynamic>.from(x)))
          .toList(),
    );
  }
}

class NotificationItem {
  final String id;
  final NotificationData notificationData;
  final String? readAt;
  final String createdAt;
  String type;

  NotificationItem({
    required this.id,
    required this.notificationData,
    this.readAt,
    required this.createdAt,
    required this.type,
  });

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    return NotificationItem(
      id: json['id'] ?? "",
      notificationData: NotificationData.fromJson(
        json['notification_data'] ?? {},
      ),
      readAt: json['read_at'],
      createdAt: json['created_at'] ?? '',
      type: json['type'] ?? '',
    );
  }

  bool get isRead => readAt != null && readAt!.isNotEmpty;

  String get formattedDate {
    try {
      final dateTime = KstDateTimeService.parseApiDateTime(createdAt);
      final difference =
          KstDateTimeService.nowUtc().difference(
            KstDateTimeService.kstToUtcInstant(dateTime),
          );

      if (difference.inDays == 0) {
        if (difference.inHours == 0) {
          if (difference.inMinutes == 0) {
            return 'Just now';
          }
          return '${difference.inMinutes} min ago';
        }
        return '${difference.inHours} hour${difference.inHours > 1 ? 's' : ''} ago';
      } else if (difference.inDays == 1) {
        return 'Yesterday';
      } else if (difference.inDays < 7) {
        return '${difference.inDays} days ago';
      } else {
        return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
      }
    } catch (e) {
      return createdAt;
    }
  }
}

class NotificationData {
  // Consult Now request fields
  final int? userId;
  final int? counselorId;
  final int? serviceId;
  final String? userName;
  final String? message;
  final String? title;

  // Message fields
  final int? messageId;
  final String? appointmentId;
  final int? senderId;
  final int? receiverId;

  NotificationData({
    this.userId,
    this.counselorId,
    this.serviceId,
    this.userName,
    this.message,
    this.title,
    this.messageId,
    this.appointmentId,
    this.senderId,
    this.receiverId,
  });

  factory NotificationData.fromJson(Map<String, dynamic> json) {
    return NotificationData(
      userId: json['user_id'],
      counselorId: json['counselor_id'],
      serviceId: json['service_id'],
      userName: json['user_name']?.toString(),
      message: json['message']?.toString(),
      title: json['title']?.toString(),
      messageId: json['message_id'],
      appointmentId: json['appointment_id']?.toString(),
      senderId: json['sender_id'],
      receiverId: json['receiver_id'],
    );
  }

  bool get isConsultNowRequest =>
      userId != null && counselorId != null && serviceId != null;

  bool get isMessage => messageId != null && appointmentId != null;

  bool get isAdminMessage =>
      (title != null && title!.isNotEmpty) ||
      (message != null &&
          message!.isNotEmpty &&
          !isConsultNowRequest &&
          !isMessage);

  bool get isCounselorApprovalMessage {
    final heading = (title ?? '').toLowerCase();
    final body = (message ?? '').toLowerCase();
    return heading.contains('counselor application') ||
        heading.contains('상담사 신청') ||
        body.contains('counselor application') ||
        body.contains('상담사 신청');
  }

  String get displayMessage {
    final body = message?.trim() ?? '';
    final heading = title?.trim() ?? '';

    // Approval notices: body alone (avoids "title: body" duplication).
    if (isCounselorApprovalMessage) {
      if (body.isNotEmpty) return body;
      if (heading.isNotEmpty) return heading;
    }

    if (heading.isNotEmpty && body.isNotEmpty) {
      return '$heading: $body';
    }
    if (heading.isNotEmpty) {
      return heading;
    }
    if (body.isNotEmpty) {
      return body;
    }
    if (isConsultNowRequest) {
      return 'New Consult Now request received.';
    }
    if (isMessage) {
      return 'New message received.';
    }
    return 'New notification';
  }

  /// Localized title for admin/approval detail dialogs.
  String get localizedTitle {
    final heading = (title ?? '').trim();
    if (heading.isEmpty) return 'Approval decision reason'.tr;
    return _localizeApprovalText(heading);
  }

  /// Localized body for admin/approval detail dialogs.
  String get localizedBody {
    final body = (message ?? '').trim();
    if (body.isEmpty) return 'No reason provided'.tr;
    return _localizeApprovalText(body);
  }

  String get localizedMessage {
    final name = userName?.trim() ?? '';
    if (isConsultNowRequest && name.isNotEmpty) {
      return 'New Consult Now request received from @name.'.trParams({
        'name': name,
      });
    }

    final raw = displayMessage;
    if (isCounselorApprovalMessage) {
      return _localizeApprovalText(raw);
    }
    if (raw == 'New Appointment Request') {
      return 'New Appointment Request'.tr;
    }
    if (raw == 'Reservation Canceled') {
      return 'Reservation Canceled'.tr;
    }
    if (raw == 'New Consult Now request received.') {
      return 'New Consult Now request received.'.tr;
    }
    if (raw.startsWith('New Consult Now request received from ') &&
        raw.endsWith('.')) {
      final extracted = raw
          .substring('New Consult Now request received from '.length)
          .replaceAll(RegExp(r'\.$'), '')
          .trim();
      if (extracted.isNotEmpty) {
        return 'New Consult Now request received from @name.'.trParams({
          'name': extracted,
        });
      }
    }
    if (raw == '[SESSION_ENDED_BY_USER]') {
      return 'SESSION_ENDED_BY_USER'.tr;
    }
    if (raw == 'New message received.') {
      return 'New message received.'.tr;
    }
    if (raw == 'New notification') {
      return 'New notification'.tr;
    }
    return raw;
  }

  /// Maps stored English approval copy (and common variants) to localized strings.
  static String _localizeApprovalText(String text) {
    final t = text.trim();

    const approvedBodyEn =
        'Your counselor application has been approved. You can now use counselor features.';
    const approvedTitleEn = 'Counselor application approved';
    const rejectedTitleEn = 'Counselor application rejected';
    const holdTitleEn = 'Counselor application on hold';
    const rejectedBodyPrefixEn =
        'Your counselor application was rejected. Reason: ';
    const holdBodyPrefixEn = 'Your counselor application is on hold. Reason: ';

    if (t == approvedBodyEn ||
        t == '$approvedTitleEn: $approvedBodyEn' ||
        t.startsWith('$approvedTitleEn:') &&
            t.contains('has been approved')) {
      return 'counselor_application_approved_body'.tr;
    }
    if (t == approvedTitleEn) {
      return 'counselor_application_approved_title'.tr;
    }
    if (t == rejectedTitleEn) {
      return 'counselor_application_rejected_title'.tr;
    }
    if (t == holdTitleEn) {
      return 'counselor_application_hold_title'.tr;
    }
    if (t.startsWith(rejectedBodyPrefixEn)) {
      final reason = t.substring(rejectedBodyPrefixEn.length).trim();
      return 'counselor_application_rejected_body'.trParams({
        'reason': reason,
      });
    }
    if (t.startsWith('$rejectedTitleEn:')) {
      final rest = t.substring(rejectedTitleEn.length + 1).trim();
      if (rest.startsWith(rejectedBodyPrefixEn)) {
        final reason = rest.substring(rejectedBodyPrefixEn.length).trim();
        return 'counselor_application_rejected_body'.trParams({
          'reason': reason,
        });
      }
      if (rest.isNotEmpty) {
        return 'counselor_application_rejected_body'.trParams({
          'reason': rest,
        });
      }
      return 'counselor_application_rejected_title'.tr;
    }
    if (t.startsWith(holdBodyPrefixEn)) {
      final reason = t.substring(holdBodyPrefixEn.length).trim();
      return 'counselor_application_hold_body'.trParams({'reason': reason});
    }
    if (t.startsWith('$holdTitleEn:')) {
      final rest = t.substring(holdTitleEn.length + 1).trim();
      if (rest.startsWith(holdBodyPrefixEn)) {
        final reason = rest.substring(holdBodyPrefixEn.length).trim();
        return 'counselor_application_hold_body'.trParams({'reason': reason});
      }
      if (rest.isNotEmpty) {
        return 'counselor_application_hold_body'.trParams({'reason': rest});
      }
      return 'counselor_application_hold_title'.tr;
    }

    return t.tr;
  }

  IconData get notificationIcon {
    if (isConsultNowRequest) {
      return Icons.video_call;
    }
    if (isMessage) {
      return Icons.chat;
    }
    if (isAdminMessage) {
      return Icons.campaign_outlined;
    }
    return Icons.notifications;
  }

  Color get notificationIconColor {
    if (isConsultNowRequest) {
      return Color(0xFF10B981); // Green
    }
    if (isMessage) {
      return Color(0xFF3B82F6); // Blue
    }
    if (isAdminMessage) {
      return Color(0xFF8B5CF6); // Purple
    }
    return Color(0xFF6B7280); // Gray
  }
}
