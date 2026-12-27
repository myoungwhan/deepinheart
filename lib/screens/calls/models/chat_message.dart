import 'package:deepinheart/services/kst_date_time_service.dart';

class ChatMessage {
  final int? id;
  final String text;
  final bool isFromCounselor;
  final DateTime timestamp;
  final String? senderName;
  final String? senderImage;
  final bool isRead;
  final String? fileUrl;

  ChatMessage({
    this.id,
    required this.text,
    required this.isFromCounselor,
    required this.timestamp,
    this.senderName,
    this.senderImage,
    this.isRead = false,
    this.fileUrl,
  });

  bool get hasFile => fileUrl != null && fileUrl!.isNotEmpty;

  bool get isImage {
    if (!hasFile) return false;
    final lowerUrl = fileUrl!.toLowerCase();
    return lowerUrl.endsWith('.png') ||
        lowerUrl.endsWith('.jpg') ||
        lowerUrl.endsWith('.jpeg') ||
        lowerUrl.endsWith('.gif') ||
        lowerUrl.endsWith('.webp');
  }
}

class ChatMessageParser {
  static List<ChatMessage> fromApiData(
    List<dynamic> messagesData, {
    required bool isCounselor,
    required int? currentUserId,
  }) {
    return messagesData
        .where((msg) {
          final messageText = msg['message']?.toString() ?? '';
          return messageText != '[SESSION_ENDED_BY_USER]';
        })
        .map((msg) {
          final senderId = msg['sender_id'];
          final messageIsFromCounselor =
              isCounselor ? senderId == currentUserId : senderId != currentUserId;

          return ChatMessage(
            id: msg['id'],
            text: msg['message'] ?? '',
            isFromCounselor: messageIsFromCounselor,
            timestamp: (msg['created_at']?.toString().isNotEmpty ?? false)
                ? KstDateTimeService.parseApiDateTime(msg['created_at'].toString())
                : KstDateTimeService.nowKst(),
            senderName: msg['sender']?['name'] ?? '',
            senderImage: msg['sender']?['image'] ?? '',
            isRead: msg['read_at'] != null,
            fileUrl: msg['file'],
          );
        })
        .toList();
  }
}
