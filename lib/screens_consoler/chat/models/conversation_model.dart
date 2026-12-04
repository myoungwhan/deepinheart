import 'package:deepinheart/services/kst_date_time_service.dart';
import 'package:get/get.dart';

/// Model for inbox Conversations API response.
class ConversationsResponse {
  final bool success;
  final String message;
  final List<ConversationData> data;

  ConversationsResponse({
    required this.success,
    required this.message,
    required this.data,
  });

  factory ConversationsResponse.fromJson(Map<String, dynamic> json) {
    return ConversationsResponse(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      data:
          (json['data'] as List<dynamic>?)
              ?.map((item) => ConversationData.fromJson(item))
              .toList() ??
          [],
    );
  }
}

class ConversationData {
  final int id;
  final int userId;
  final int counselorId;
  final String? lastMessageAt;
  final int unreadCount;
  final LastMessage? lastMessage;
  final ConversationPerson? user;
  final ConversationPerson? counselor;

  ConversationData({
    required this.id,
    required this.userId,
    required this.counselorId,
    this.lastMessageAt,
    this.unreadCount = 0,
    this.lastMessage,
    this.user,
    this.counselor,
  });

  factory ConversationData.fromJson(Map<String, dynamic> json) {
    return ConversationData(
      id: json['id'] ?? 0,
      userId: json['user_id'] ?? 0,
      counselorId: json['counselor_id'] ?? 0,
      lastMessageAt: json['last_message_at']?.toString(),
      unreadCount: json['unread_count'] is int
          ? json['unread_count'] as int
          : int.tryParse(json['unread_count']?.toString() ?? '0') ?? 0,
      lastMessage: json['last_message'] != null
          ? LastMessage.fromJson(json['last_message'])
          : null,
      user: json['user'] != null
          ? ConversationPerson.fromJson(json['user'])
          : null,
      counselor: json['counselor'] != null
          ? ConversationPerson.fromJson(json['counselor'])
          : null,
    );
  }

  String partnerName({required bool isCounselorView}) =>
      isCounselorView
          ? (user?.displayName.isNotEmpty == true
              ? user!.displayName
              : 'Unknown')
          : (counselor?.displayName.isNotEmpty == true
              ? counselor!.displayName
              : 'Unknown');

  String? partnerImage({required bool isCounselorView}) =>
      isCounselorView ? user?.image : counselor?.image;

  bool partnerIsOnline({required bool isCounselorView}) =>
      isCounselorView
          ? (user?.isOnline ?? false)
          : (counselor?.isOnline ?? false);

  String partnerInitial({required bool isCounselorView}) {
    final name = partnerName(isCounselorView: isCounselorView);
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }

  int? partnerId({required bool isCounselorView}) =>
      isCounselorView ? user?.id : counselor?.id;

  bool get hasUnread =>
      unreadCount > 0 || (lastMessage != null && lastMessage!.readAt == null);

  String get formattedTime {
    final createdAt = lastMessage?.createdAt;
    if (createdAt == null || createdAt.isEmpty) return '';

    try {
      final date = KstDateTimeService.parseApiDateTime(createdAt);
      final now = KstDateTimeService.nowKst();
      final today =
          KstDateTimeService.kstDateOnly(now.year, now.month, now.day);
      final messageDate =
          KstDateTimeService.kstDateOnly(date.year, date.month, date.day);

      if (KstDateTimeService.isSameKstDay(messageDate, today)) {
        final hour =
            date.hour > 12 ? date.hour - 12 : (date.hour == 0 ? 12 : date.hour);
        final period = date.hour >= 12 ? 'PM' : 'AM';
        return '$hour:${date.minute.toString().padLeft(2, '0')} $period';
      } else if (KstDateTimeService.isSameKstDay(
        messageDate,
        today.subtract(const Duration(days: 1)),
      )) {
        return 'Yesterday';
      } else {
        return '${date.month}/${date.day}/${date.year}';
      }
    } catch (e) {
      return '';
    }
  }

  String get displayMessage {
    final msg = lastMessage?.message ?? '';
    if (msg.isEmpty) {
      return 'Start the conversation!'.tr;
    }
    return msg;
  }
}

class LastMessage {
  final int id;
  final int? appointmentId;
  final int? conversationId;
  final int senderId;
  final int receiverId;
  final String message;
  final String? file;
  final String createdAt;
  final String? readAt;

  LastMessage({
    required this.id,
    this.appointmentId,
    this.conversationId,
    required this.senderId,
    required this.receiverId,
    required this.message,
    this.file,
    required this.createdAt,
    this.readAt,
  });

  factory LastMessage.fromJson(Map<String, dynamic> json) {
    return LastMessage(
      id: json['id'] ?? 0,
      appointmentId: json['appointment_id'],
      conversationId: json['conversation_id'],
      senderId: json['sender_id'] ?? 0,
      receiverId: json['receiver_id'] ?? 0,
      message: json['message'] ?? '',
      file: json['file'],
      createdAt: json['created_at'] ?? '',
      readAt: json['read_at'],
    );
  }
}

class ConversationPerson {
  final int id;
  final String name;
  final String nickName;
  final String? image;
  final bool isOnline;
  final String lastSeen;

  ConversationPerson({
    required this.id,
    required this.name,
    this.nickName = '',
    this.image,
    this.isOnline = false,
    this.lastSeen = 'Never',
  });

  String get displayName {
    final nick = nickName.trim();
    if (nick.isNotEmpty) return nick;
    return name.trim();
  }

  factory ConversationPerson.fromJson(Map<String, dynamic> json) {
    return ConversationPerson(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      nickName: json['nick_name']?.toString() ?? '',
      image: json['image'],
      isOnline: json['is_online'] ?? false,
      lastSeen: json['last_seen'] ?? 'Never',
    );
  }
}
