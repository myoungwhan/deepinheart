import 'package:deepinheart/Controller/Model/notification_model.dart';
import 'package:deepinheart/Controller/Viewmodel/notification_provider.dart';
import 'package:deepinheart/screens_consoler/widgets/all_notifications_screen.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

class NotificationDropdown extends StatelessWidget {
  const NotificationDropdown({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<NotificationProvider>(
      builder: (context, notificationProvider, child) {
        final notifications = notificationProvider.notifications;
        final unreadCount = notificationProvider.unreadCount;

        return Dialog(
          backgroundColor: Colors.transparent,
          alignment: Alignment.topCenter,
          insetPadding: EdgeInsets.only(
            top: 60.h,
            right: 16.w,
            left: Get.width - 320.w,
          ),
          child: Container(
            width: 300.w,
            constraints: BoxConstraints(maxHeight: Get.height * 0.7),
            decoration: BoxDecoration(
              color: context.surfaceColor,
              borderRadius: BorderRadius.circular(12.r),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 16.w,
                    vertical: 12.h,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: context.borderThemeColor(Colors.grey[200]),
                        width: 1,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: CustomText(
                          text:
                              unreadCount > 0
                                  ? '${"You have".tr} $unreadCount ${unreadCount > 1 ? "new notifications".tr : "new notification".tr}'
                                  : 'No new notifications'.tr,
                          fontSize: FontConstants.font_14,
                          weight: FontWeightConstants.semiBold,
                          color: context.themed(Colors.black87, Colors.white),
                        ),
                      ),
                      if (notifications.isNotEmpty)
                        GestureDetector(
                          onTap: notificationProvider.isDeletingAll
                              ? null
                              : () => notificationProvider
                                  .deleteAllNotifications(context),
                          child: Padding(
                            padding: EdgeInsets.only(right: 12.w),
                            child: notificationProvider.isDeletingAll
                                ? SizedBox(
                                    width: 20.w,
                                    height: 20.w,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        primaryColor,
                                      ),
                                    ),
                                  )
                                : Icon(
                                    Icons.delete_outline,
                                    size: 20.w,
                                    color: Colors.grey[600],
                                  ),
                          ),
                        ),
                      GestureDetector(
                        onTap: () => Get.back(),
                        child: Icon(
                          Icons.close,
                          size: 20.w,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),

                // Notifications List
                Flexible(
                  child:
                      notificationProvider.isLoading
                          ? Center(
                            child: Padding(
                              padding: EdgeInsets.all(20.w),
                              child: CircularProgressIndicator(
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  primaryColor,
                                ),
                              ),
                            ),
                          )
                          : notifications.isEmpty
                          ? Center(
                            child: Padding(
                              padding: EdgeInsets.all(40.w),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.notifications_none,
                                    size: 48.w,
                                    color: Colors.grey[300],
                                  ),
                                  SizedBox(height: 16.h),
                                  CustomText(
                                    text: 'No notifications'.tr,
                                    fontSize: FontConstants.font_14,
                                    weight: FontWeightConstants.medium,
                                    color: Colors.grey[500],
                                  ),
                                ],
                              ),
                            ),
                          )
                          : ListView.separated(
                            shrinkWrap: true,
                            padding: EdgeInsets.symmetric(vertical: 8.h),
                            itemCount:
                                notifications.length > 5
                                    ? 5
                                    : notifications.length,
                            separatorBuilder:
                                (context, index) =>
                                    Divider(
                                      height: 1,
                                      color: context.borderThemeColor(
                                        Colors.grey[200],
                                      ),
                                    ),
                            itemBuilder: (context, index) {
                              final notification = notifications[index];
                              return _buildNotificationItem(
                                context,
                                notification,
                                notificationProvider,
                              );
                            },
                          ),
                ),

                // Footer - See all notifications
                if (notifications.length > 5)
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 16.w,
                      vertical: 12.h,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(
                          color: context.borderThemeColor(Colors.grey[200]),
                          width: 1,
                        ),
                      ),
                    ),
                    child: GestureDetector(
                      onTap: () {
                        Get.back();
                        Get.to(() => AllNotificationsScreen());
                      },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CustomText(
                            text: 'See all notifications'.tr,
                            fontSize: FontConstants.font_13,
                            weight: FontWeightConstants.medium,
                            color: Colors.grey[600],
                          ),
                          SizedBox(width: 8.w),
                          Icon(
                            Icons.arrow_forward_ios,
                            size: 12.w,
                            color: Colors.grey[600],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildNotificationItem(
    BuildContext context,
    NotificationItem notification,
    NotificationProvider notificationProvider,
  ) {
    final notificationData = notification.notificationData;
    final isRead = notification.isRead;
    final isDeleting =
        notificationProvider.isDeletingNotification(notification.id);
    final message = notificationData.localizedMessage;
    final isAdmin = notificationData.isAdminMessage;
    final displayText = isAdmin
        ? message
        : (message.length > 60 ? '${message.substring(0, 60)}...' : message);

    return GestureDetector(
      onTap: isDeleting
          ? null
          : () async {
              if (!isRead) {
                await notificationProvider.markAsRead(context, notification.id);
              }
              if (isAdmin && context.mounted) {
                await _showAdminNotificationDetail(
                  context,
                  notificationData,
                );
              }
            },
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
        color:
            isRead
                ? context.surfaceColor
                : primaryColorConsulor.withAlpha(context.isDark ? 40 : 20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40.w,
              height: 40.w,
              decoration: BoxDecoration(
                color: notificationData.notificationIconColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                notificationData.notificationIcon,
                size: 20.w,
                color: notificationData.notificationIconColor,
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomText(
                    text: displayText,
                    fontSize: FontConstants.font_13,
                    weight:
                        isRead
                            ? FontWeightConstants.regular
                            : FontWeightConstants.semiBold,
                    color: context.themed(Colors.black87, Colors.white),
                  ),
                  SizedBox(height: 4.h),
                  CustomText(
                    text: notification.formattedDate,
                    fontSize: FontConstants.font_11,
                    weight: FontWeightConstants.regular,
                    color: Colors.grey[500],
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 24.w,
              height: 24.w,
              child: isDeleting
                  ? Padding(
                      padding: EdgeInsets.all(3.w),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          primaryColor,
                        ),
                      ),
                    )
                  : GestureDetector(
                      onTap: () => notificationProvider.deleteNotification(
                        context,
                        notification.id,
                      ),
                      child: Icon(
                        Icons.close,
                        size: 18.w,
                        color: Colors.grey[500],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAdminNotificationDetail(
    BuildContext context,
    NotificationData data,
  ) async {
    final title = (data.title ?? '').trim();
    final body = (data.message ?? '').trim();
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: CustomText(
            text: title.isNotEmpty
                ? title
                : 'Approval decision reason'.tr,
            fontSize: FontConstants.font_16,
            weight: FontWeightConstants.semiBold,
          ),
          content: SingleChildScrollView(
            child: CustomText(
              text: body.isNotEmpty ? body : 'No reason provided'.tr,
              fontSize: FontConstants.font_14,
              weight: FontWeightConstants.regular,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('Close'.tr),
            ),
          ],
        );
      },
    );
  }
}
