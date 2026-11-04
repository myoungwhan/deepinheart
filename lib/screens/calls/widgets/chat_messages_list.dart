import 'package:cached_network_image/cached_network_image.dart';
import 'package:deepinheart/screens/calls/models/chat_message.dart';
import 'package:deepinheart/services/kst_date_time_service.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

class ChatMessagesList extends StatelessWidget {
  final List<ChatMessage> messages;
  final ScrollController? scrollController;
  final bool isCounselor;
  final String partnerName;

  const ChatMessagesList({
    super.key,
    required this.messages,
    this.scrollController,
    required this.isCounselor,
    required this.partnerName,
  });

  @override
  Widget build(BuildContext context) {
    if (messages.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.chat_bubble_outline,
              size: 64.w,
              color: Colors.grey[300],
            ),
            SizedBox(height: 16.h),
            CustomText(
              text: 'No messages yet'.tr,
              fontSize: FontConstants.font_16,
              weight: FontWeightConstants.medium,
              color: Colors.grey[500],
            ),
            SizedBox(height: 8.h),
            CustomText(
              text: 'Start the conversation!'.tr,
              fontSize: FontConstants.font_14,
              weight: FontWeightConstants.regular,
              color: Colors.grey[400],
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      controller: scrollController,
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final message = messages[index];
        final showDateSeparator = index == 0 ||
            !KstDateTimeService.isSameKstDay(
              messages[index - 1].timestamp,
              message.timestamp,
            );

        return Column(
          children: [
            if (showDateSeparator) _DateSeparator(date: message.timestamp),
            _MessageBubble(
              message: message,
              isCounselor: isCounselor,
              partnerName: partnerName,
            ),
          ],
        );
      },
    );
  }
}

class _DateSeparator extends StatelessWidget {
  final DateTime date;

  const _DateSeparator({required this.date});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(vertical: 16.h),
      child: Center(
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 6.h),
          decoration: BoxDecoration(
            color: context.surfaceAltColor(Colors.grey[200]!),
            borderRadius: BorderRadius.circular(16.r),
          ),
          child: CustomText(
            text: _formatDateSeparator(date),
            fontSize: FontConstants.font_12,
            weight: FontWeightConstants.medium,
            color: context.textSecondaryColor(Colors.grey[600]!),
          ),
        ),
      ),
    );
  }

  String _formatDateSeparator(DateTime date) {
    final now = KstDateTimeService.nowKst();
    final today = KstDateTimeService.kstDateOnly(now.year, now.month, now.day);
    final messageDate =
        KstDateTimeService.kstDateOnly(date.year, date.month, date.day);

    if (KstDateTimeService.isSameKstDay(messageDate, today)) {
      return 'Today';
    }
    if (KstDateTimeService.isSameKstDay(
      messageDate,
      today.subtract(const Duration(days: 1)),
    )) {
      return 'Yesterday';
    }
    return DateFormat('M/d/yyyy').format(date);
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isCounselor;
  final String partnerName;

  const _MessageBubble({
    required this.message,
    required this.isCounselor,
    required this.partnerName,
  });

  @override
  Widget build(BuildContext context) {
    final isMyMessage =
        isCounselor ? message.isFromCounselor : !message.isFromCounselor;

    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      child: Row(
        mainAxisAlignment:
            isMyMessage ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMyMessage) ...[
            CircleAvatar(
              radius: 18.r,
              backgroundColor: context.surfaceAltColor(const Color(0xFFE8E8E8)),
              child: CustomText(
                text: _getInitials(message.senderName ?? partnerName),
                fontSize: FontConstants.font_12,
                weight: FontWeightConstants.semiBold,
                color: const Color(0xFF7C4DFF),
              ),
            ),
            SizedBox(width: 8.w),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment:
                  isMyMessage ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                Container(
                  constraints: BoxConstraints(maxWidth: Get.width * 0.7),
                  decoration: BoxDecoration(
                    color: isMyMessage ? primaryColor : context.surfaceColor,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(18.r),
                      topRight: Radius.circular(18.r),
                      bottomLeft: Radius.circular(isMyMessage ? 18.r : 4.r),
                      bottomRight: Radius.circular(isMyMessage ? 4.r : 18.r),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 5,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (message.hasFile) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(18.r),
                            topRight: Radius.circular(18.r),
                            bottomLeft: Radius.circular(
                              message.text.isNotEmpty
                                  ? 0
                                  : (isMyMessage ? 18.r : 4.r),
                            ),
                            bottomRight: Radius.circular(
                              message.text.isNotEmpty
                                  ? 0
                                  : (isMyMessage ? 4.r : 18.r),
                            ),
                          ),
                          child: GestureDetector(
                            onTap: () {
                              if (message.isImage) {
                                _showFullScreenImage(context, message.fileUrl!);
                              } else {
                                _openFile(message.fileUrl!);
                              }
                            },
                            child: message.isImage
                                ? CachedNetworkImage(
                                    imageUrl: message.fileUrl!,
                                    width: Get.width * 0.65,
                                    height: 200.h,
                                    fit: BoxFit.cover,
                                    placeholder: (context, url) => Container(
                                      width: Get.width * 0.65,
                                      height: 200.h,
                                      color: context.surfaceAltColor(
                                        Colors.grey[200]!,
                                      ),
                                      child: Center(
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                            primaryColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                    errorWidget: (context, url, error) =>
                                        Container(
                                      width: Get.width * 0.65,
                                      height: 200.h,
                                      color: context.surfaceAltColor(
                                        Colors.grey[200]!,
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.broken_image,
                                            color: Colors.grey[400],
                                            size: 40.w,
                                          ),
                                          SizedBox(height: 8.h),
                                          CustomText(
                                            text: 'Failed to load image',
                                            fontSize: FontConstants.font_12,
                                            color: Colors.grey[500],
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                : _FileAttachment(
                                    fileUrl: message.fileUrl!,
                                    isMyMessage: isMyMessage,
                                  ),
                          ),
                        ),
                      ],
                      if (message.text.isNotEmpty)
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 16.w,
                            vertical: 12.h,
                          ),
                          child: CustomText(
                            text: message.text,
                            fontSize: FontConstants.font_14,
                            weight: FontWeightConstants.regular,
                            color: isMyMessage
                                ? Colors.white
                                : context.themed(Colors.black87, Colors.white),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(height: 4.h),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CustomText(
                      text: DateFormat('h:mm a').format(message.timestamp),
                      fontSize: FontConstants.font_11,
                      weight: FontWeightConstants.regular,
                      color: Colors.grey[500],
                    ),
                    if (isMyMessage && message.isRead) ...[
                      SizedBox(width: 4.w),
                      CustomText(
                        text: 'Read',
                        fontSize: FontConstants.font_11,
                        weight: FontWeightConstants.regular,
                        color: Colors.grey[500],
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _getInitials(String name) {
    if (name.isEmpty) return '?';
    final parts = name.split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name[0].toUpperCase();
  }

  void _showFullScreenImage(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            GestureDetector(
              onTap: () => Get.back(),
              child: Container(
                width: Get.width,
                height: Get.height,
                color: Colors.black.withOpacity(0.9),
                child: InteractiveViewer(
                  panEnabled: true,
                  boundaryMargin: const EdgeInsets.all(20),
                  minScale: 0.5,
                  maxScale: 4,
                  child: CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.contain,
                    placeholder: (context, url) => const Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                    errorWidget: (context, url, error) => Center(
                      child: Icon(
                        Icons.broken_image,
                        color: Colors.white54,
                        size: 64.w,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 50.h,
              right: 20.w,
              child: GestureDetector(
                onTap: () => Get.back(),
                child: Container(
                  padding: EdgeInsets.all(10.w),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.5),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.close, color: Colors.white, size: 24.w),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openFile(String fileUrl) async {
    try {
      await UIHelper.launchInBrowser1(Uri.parse(fileUrl));
    } catch (_) {
      Get.snackbar(
        'Error'.tr,
        'Could not open file'.tr,
        backgroundColor: Colors.red,
        colorText: Colors.white,
        snackPosition: SnackPosition.TOP,
      );
    }
  }
}

class _FileAttachment extends StatelessWidget {
  final String fileUrl;
  final bool isMyMessage;

  const _FileAttachment({
    required this.fileUrl,
    required this.isMyMessage,
  });

  @override
  Widget build(BuildContext context) {
    final fileName = fileUrl.split('/').last;
    final extension = fileName.split('.').last.toUpperCase();

    return GestureDetector(
      onTap: () async {
        try {
          await UIHelper.launchInBrowser1(Uri.parse(fileUrl));
        } catch (_) {
          Get.snackbar(
            'Error'.tr,
            'Could not open file'.tr,
            backgroundColor: Colors.red,
            colorText: Colors.white,
            snackPosition: SnackPosition.TOP,
          );
        }
      },
      child: Container(
        width: Get.width * 0.65,
        padding: EdgeInsets.all(12.w),
        child: Row(
          children: [
            Container(
              width: 44.w,
              height: 44.w,
              decoration: BoxDecoration(
                color: isMyMessage
                    ? Colors.white.withOpacity(0.2)
                    : primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Icon(
                _getFileIcon(extension),
                color: isMyMessage ? Colors.white : primaryColor,
                size: 24.w,
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomText(
                    text: fileName.length > 20
                        ? '${fileName.substring(0, 17)}...'
                        : fileName,
                    fontSize: FontConstants.font_13,
                    weight: FontWeightConstants.medium,
                    color: isMyMessage
                        ? Colors.white
                        : context.themed(Colors.black87, Colors.white),
                  ),
                  SizedBox(height: 2.h),
                  CustomText(
                    text: '$extension File',
                    fontSize: FontConstants.font_11,
                    weight: FontWeightConstants.regular,
                    color: isMyMessage ? Colors.white70 : Colors.grey[500],
                  ),
                ],
              ),
            ),
            Icon(
              Icons.download,
              color: isMyMessage ? Colors.white70 : Colors.grey[400],
              size: 20.w,
            ),
          ],
        ),
      ),
    );
  }

  IconData _getFileIcon(String extension) {
    switch (extension.toLowerCase()) {
      case 'pdf':
        return Icons.picture_as_pdf;
      case 'doc':
      case 'docx':
        return Icons.description;
      case 'xls':
      case 'xlsx':
        return Icons.table_chart;
      case 'ppt':
      case 'pptx':
        return Icons.slideshow;
      case 'zip':
      case 'rar':
        return Icons.folder_zip;
      case 'mp3':
      case 'wav':
      case 'aac':
        return Icons.audio_file;
      case 'mp4':
      case 'mov':
      case 'avi':
        return Icons.video_file;
      default:
        return Icons.insert_drive_file;
    }
  }
}
