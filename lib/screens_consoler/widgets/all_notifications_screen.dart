import 'package:deepinheart/Controller/Model/notification_model.dart';
import 'package:deepinheart/Controller/Viewmodel/notification_provider.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

class AllNotificationsScreen extends StatefulWidget {
  const AllNotificationsScreen({Key? key}) : super(key: key);

  @override
  State<AllNotificationsScreen> createState() =>
      _AllNotificationsScreenState();
}

class _AllNotificationsScreenState extends State<AllNotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<NotificationProvider>().fetchNotifications(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final headerIconColor = context.themed(Colors.black87, Colors.white);
    return Scaffold(
      backgroundColor: context.themed(Colors.white, darkScaffoldColor),
      appBar: AppBar(
        backgroundColor: context.themed(Colors.white, darkScaffoldColor),
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: headerIconColor),
          onPressed: () => Get.back(),
        ),
        title: CustomText(
          text: 'Notifications'.tr,
          fontSize: FontConstants.font_18,
          weight: FontWeightConstants.bold,
          color: headerIconColor,
        ),
        actions: [
          Consumer<NotificationProvider>(
            builder: (context, notificationProvider, child) {
              final notifications = notificationProvider.notifications;
              final unreadCount = notificationProvider.unreadCount;

              if (notifications.isEmpty) {
                return const SizedBox.shrink();
              }

              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (unreadCount > 0)
                    IconButton(
                      icon: Icon(Icons.done_all, color: headerIconColor),
                      tooltip: 'Mark all as read'.tr,
                      onPressed: () async {
                        await notificationProvider.markAllAsRead(context);
                      },
                    ),
                  IconButton(
                    icon: notificationProvider.isDeletingAll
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
                        : Icon(Icons.delete_outline, color: headerIconColor),
                    tooltip: 'Delete all notifications'.tr,
                    onPressed: notificationProvider.isDeletingAll
                        ? null
                        : () => notificationProvider
                            .deleteAllNotifications(context),
                  ),
                ],
              );
            },
          ),
        ],
      ),
      body: Consumer<NotificationProvider>(
        builder: (context, notificationProvider, child) {
          final notifications = notificationProvider.notifications;

          if (notificationProvider.isLoading) {
            return Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
              ),
            );
          }

          if (notificationProvider.error != null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 64.w, color: Colors.grey[400]),
                  SizedBox(height: 16.h),
                  CustomText(
                    text: notificationProvider.error!,
                    fontSize: FontConstants.font_14,
                    color: context.textSecondaryColor(Colors.grey[600]!),
                  ),
                  SizedBox(height: 16.h),
                  ElevatedButton(
                    onPressed: () {
                      notificationProvider.fetchNotifications(context);
                    },
                    child: CustomText(text: 'Retry'.tr),
                  ),
                ],
              ),
            );
          }

          if (notifications.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.notifications_none,
                    size: 64.w,
                    color: Colors.grey[300],
                  ),
                  SizedBox(height: 16.h),
                  CustomText(
                    text: 'No notifications'.tr,
                    fontSize: FontConstants.font_16,
                    weight: FontWeightConstants.medium,
                    color: Colors.grey[500],
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              await notificationProvider.refreshNotifications(context);
            },
            child: ListView.separated(
              padding: EdgeInsets.symmetric(vertical: 8.h),
              itemCount: notifications.length,
              separatorBuilder: (context, index) => Divider(
                height: 1,
                color: context.borderThemeColor(Colors.grey[200]),
              ),
              itemBuilder: (context, index) {
                final notification = notifications[index];
                return _buildNotificationItem(
                  notification,
                  notificationProvider,
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildNotificationItem(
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
        : (message.length > 100 ? '${message.substring(0, 100)}...' : message);

    return GestureDetector(
      onTap: isDeleting
          ? null
          : () async {
              if (!isRead) {
                await notificationProvider.markAsRead(context, notification.id);
              }
              if (isAdmin && mounted) {
                await _showAdminNotificationDetail(notificationData);
              }
            },
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
        color: isRead
            ? context.themed(Colors.white, darkScaffoldColor)
            : context.themed(
                Colors.blue[50]!,
                primaryColorConsulor.withAlpha(40),
              ),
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
                    weight: isRead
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

  Future<void> _showAdminNotificationDetail(NotificationData data) async {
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
