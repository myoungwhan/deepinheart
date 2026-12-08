import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:deepinheart/Controller/Model/client_details_model.dart';
import 'package:deepinheart/Controller/Viewmodel/counselor_appointment_provider.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/config/agora_config.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:deepinheart/screens/calls/chat_screen.dart';
import 'package:deepinheart/screens_consoler/chat/models/conversation_model.dart';
import 'package:deepinheart/screens_consoler/models/appointment_model.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/confirm_blacklist_dialog.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/counselor_booking_design_tokens.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

Future<void> showClientDetailsDialog({
  required BuildContext context,
  required AppointmentData appointment,
}) {
  final clientId = appointment.user?.id;
  if (clientId == null || clientId == 0) {
    Get.snackbar(
      'Error'.tr,
      'Client information is not available'.tr,
      snackPosition: SnackPosition.TOP,
      backgroundColor: Colors.orange,
      colorText: Colors.white,
    );
    return Future.value();
  }

  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) {
      return ClientDetailsDialog(
        hostContext: context,
        appointment: appointment,
        clientId: clientId,
      );
    },
  );
}

class ClientDetailsDialog extends StatefulWidget {
  final BuildContext hostContext;
  final AppointmentData appointment;
  final int clientId;

  const ClientDetailsDialog({
    super.key,
    required this.hostContext,
    required this.appointment,
    required this.clientId,
  });

  @override
  State<ClientDetailsDialog> createState() => _ClientDetailsDialogState();
}

class _ClientDetailsDialogState extends State<ClientDetailsDialog> {
  ClientDetailsData? _details;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final data = await widget.hostContext
          .read<CounselorAppointmentProvider>()
          .fetchClientDetails(
            context: widget.hostContext,
            userId: widget.clientId,
          );

      if (!mounted) return;
      setState(() {
        _details = data;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _openChat() async {
    final appointment = widget.appointment;
    final clientId = appointment.user?.id ?? widget.clientId;
    final clientName =
        (_details?.client.displayName.isNotEmpty == true ? _details!.client.displayName : (appointment.user?.displayName.isNotEmpty == true ? appointment.user!.displayName : 'Client'));
    final isChat = appointment.method.toLowerCase() == 'chat';

    // Finished consultations: open inbox chat with message input.
    if (appointment.isCompleted) {
      if (clientId <= 0) {
        Get.snackbar(
          'Error'.tr,
          'Client information is not available'.tr,
          snackPosition: SnackPosition.TOP,
          backgroundColor: Colors.orange,
          colorText: Colors.white,
        );
        return;
      }

      Get.back();

      await Future<void>.delayed(Duration.zero);
      if (!widget.hostContext.mounted) return;

      Get.dialog(
        const Center(child: CircularProgressIndicator()),
        barrierDismissible: false,
      );

      try {
        final token =
            widget.hostContext.read<UserViewModel>().userModel?.data.token;
        if (token == null || token.isEmpty) {
          if (Get.isDialogOpen == true) Get.back();
          Get.snackbar(
            'Error'.tr,
            'User not authenticated'.tr,
            snackPosition: SnackPosition.TOP,
            backgroundColor: Colors.red,
            colorText: Colors.white,
          );
          return;
        }

        final response = await http.post(
          Uri.parse(ApiEndPoints.CONVERSATIONS_FIND_OR_CREATE),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({'user_id': clientId}),
        );

        if (Get.isDialogOpen == true) Get.back();

        final data = jsonDecode(response.body) as Map<String, dynamic>;
        if ((response.statusCode == 200 || response.statusCode == 201) &&
            data['success'] == true &&
            data['data'] != null) {
          final raw = data['data'];
          final Map<String, dynamic> conversationJson;
          if (raw is Map<String, dynamic>) {
            // JsonResource may nest again under "data".
            if (raw['data'] is Map<String, dynamic> && raw['id'] == null) {
              conversationJson = Map<String, dynamic>.from(raw['data'] as Map);
            } else {
              conversationJson = raw;
            }
          } else {
            throw Exception('Invalid conversation response');
          }

          final conversation = ConversationData.fromJson(conversationJson);

          Get.to(
            () => ChatScreen(
              mode: ChatMode.inbox,
              conversationId: conversation.id,
              counselorName: conversation.partnerName(isCounselorView: true),
              channelName: '',
              userId: conversation.userId,
              counselorId: conversation.counselorId,
              isCounselor: true,
              isTroat: false,
            ),
          );
          return;
        }

        Get.snackbar(
          'Error'.tr,
          (data['message'] as String?) ??
              'Failed to open chat. Please try again.'.tr,
          snackPosition: SnackPosition.TOP,
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      } catch (e) {
        if (Get.isDialogOpen == true) Get.back();
        debugPrint('❌ Error opening inbox chat: $e');
        Get.snackbar(
          'Error'.tr,
          'Failed to open chat. Please try again.'.tr,
          snackPosition: SnackPosition.TOP,
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
      return;
    }

    // Active consultation chat (in-progress chat method).
    if (appointment.id <= 0) {
      Get.snackbar(
        'Error'.tr,
        'Chat is not available for this consultation'.tr,
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    if (!isChat) {
      Get.snackbar(
        'Notice'.tr,
        'Messaging is available after the consultation'.tr,
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    final channelName = appointment.chanelId;
    final counselorRate = appointment.reservedCoins > 0
        ? appointment.reservedCoins.toDouble()
        : appointment.methodCoins > 0
            ? appointment.methodCoins.toDouble()
            : 50.0;

    Get.back();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!widget.hostContext.mounted) return;

      Get.to(
        () => ChatScreen(
          isCounselor: true,
          counselorName: clientName,
          channelName: channelName,
          userId: appointment.user?.id ?? AgoraConfig.generateUserId(),
          counselorRate: counselorRate,
          appointmentId: appointment.id,
          counselorId: appointment.counselor.id,
          isTroat: appointment.isTroat,
        ),
      );
    });
  }

  Future<void> _onBlacklistTap() async {
    final isBlocked = _details?.isBlocked == true;

    final confirmed = await showConfirmBlacklistDialog(
      context: context,
      isUnblacklist: isBlocked,
    );
    if (confirmed != true || !mounted) return;

    final provider = widget.hostContext.read<CounselorAppointmentProvider>();
    final success = isBlocked
        ? await provider.unblockClient(
            context: widget.hostContext,
            clientId: widget.clientId,
          )
        : await provider.blockClient(
            context: widget.hostContext,
            clientId: widget.clientId,
          );

    if (!mounted) return;

    if (success) {
      setState(() {
        _details = _details?.copyWith(isBlocked: !isBlocked);
      });
      Get.snackbar(
        'Success'.tr,
        isBlocked
            ? 'Client unblacklisted successfully'.tr
            : 'Client blacklisted successfully'.tr,
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.green,
        colorText: Colors.white,
      );
    } else {
      Get.snackbar(
        'Error'.tr,
        isBlocked
            ? 'Failed to unblacklist client'.tr
            : 'Failed to blacklist client'.tr,
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  String _clientSubtitle(ClientSummary client) {
    final key = client.isRegular
        ? 'Regular Client · @count sessions total'
        : 'New Client · @count sessions total';
    return key.trParams({'count': '${client.totalSessions}'});
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 16.w),
      child: Container(
        width: 340.w,
        constraints: BoxConstraints(maxHeight: Get.height * 0.85),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(24.w),
                child: _buildBody(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 8.h, 8.w, 8.h),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: CounselorBookingDesignTokens.dividerGrey),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(left: 8.w),
              child: CustomText(
                text: 'Customer Details'.tr,
                fontSize: FontConstants.font_18,
                weight: FontWeightConstants.semiBold,
                color: CounselorBookingDesignTokens.titleDark,
              ),
            ),
          ),
          // Larger tap target so the close control is easy to hit on mobile.
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            tooltip: 'Close'.tr,
            constraints: BoxConstraints(minWidth: 48.w, minHeight: 48.h),
            padding: EdgeInsets.all(12.w),
            splashRadius: 24.r,
            icon: Icon(
              Icons.close,
              size: 22.sp,
              color: CounselorBookingDesignTokens.labelGrey,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 48.h),
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null) {
      return Column(
        children: [
          CustomText(
            text: _error!,
            fontSize: FontConstants.font_14,
            color: Colors.red,
            align: TextAlign.center,
          ),
          UIHelper.verticalSpaceMd,
          TextButton(
            onPressed: _loadDetails,
            child: CustomText(text: 'Retry'.tr),
          ),
        ],
      );
    }

    final details = _details!;
    final client = details.client;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _buildAvatar(client),
            SizedBox(width: 16.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomText(
                    text: client.displayName,
                    fontSize: FontConstants.font_16,
                    weight: FontWeightConstants.medium,
                    color: CounselorBookingDesignTokens.titleDark,
                  ),
                  SizedBox(height: 4.h),
                  CustomText(
                    text: _clientSubtitle(client),
                    fontSize: FontConstants.font_14,
                    color: CounselorBookingDesignTokens.placeholderGrey,
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 16.h),
        Row(
          children: [
            Expanded(child: _statCard(
              value: details.averageRating.toStringAsFixed(1),
              label: 'Average Rating'.tr,
            )),
            SizedBox(width: 16.w),
            Expanded(child: _statCard(
              value: '${details.noShowCount}',
              label: 'No-shows'.tr,
            )),
          ],
        ),
        SizedBox(height: 16.h),
        CustomText(
          text: 'Recent Sessions'.tr,
          fontSize: FontConstants.font_14,
          weight: FontWeightConstants.medium,
          color: CounselorBookingDesignTokens.titleDark,
        ),
        SizedBox(height: 8.h),
        if (details.recentSessions.isEmpty)
          CustomText(
            text: 'No recent sessions'.tr,
            fontSize: FontConstants.font_14,
            color: CounselorBookingDesignTokens.labelGrey,
          )
        else
          ...details.recentSessions.map(_recentSessionRow),
        SizedBox(height: 16.h),
        Row(
          children: [
            Expanded(
              child: _actionButton(
                label: details.isBlocked ? 'Unblacklist'.tr : 'Blacklist'.tr,
                backgroundColor: details.isBlocked
                    ? context.surfaceAltColor(const Color(0xFFF3F4F6))
                    : const Color(0xFFFEF2F2),
                textColor: details.isBlocked
                    ? context.themed(const Color(0xFF374151), Colors.white)
                    : const Color(0xFFDC2626),
                onTap: _onBlacklistTap,
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: _actionButton(
                label: 'Send Message'.tr,
                backgroundColor: const Color(0xFF3B82F6),
                textColor: Colors.white,
                onTap: _openChat,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAvatar(ClientSummary client) {
    final imageUrl = client.image != null && client.image!.isNotEmpty
        ? ApiEndPoints.fixApiUrl(client.image)
        : null;

    return Container(
      width: 48.w,
      height: 48.w,
      decoration: const BoxDecoration(
        color: Color(0xFFDBEAFE),
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      child: imageUrl != null
          ? CachedNetworkImage(
              imageUrl: imageUrl,
              fit: BoxFit.cover,
              errorWidget: (_, __, ___) => _initialAvatar(client.initial),
            )
          : _initialAvatar(client.initial),
    );
  }

  Widget _initialAvatar(String initial) {
    return Center(
      child: CustomText(
        text: initial,
        fontSize: FontConstants.font_18,
        weight: FontWeightConstants.medium,
        color: const Color(0xFF2563EB),
      ),
    );
  }

  Widget _statCard({required String value, required String label}) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: context.surfaceAltColor(const Color(0xFFF9FAFB)),
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Column(
        children: [
          CustomText(
            text: value,
            fontSize: FontConstants.font_18,
            weight: FontWeightConstants.bold,
            color: CounselorBookingDesignTokens.titleDark,
            align: TextAlign.center,
          ),
          SizedBox(height: 4.h),
          CustomText(
            text: label,
            fontSize: FontConstants.font_12,
            color: CounselorBookingDesignTokens.placeholderGrey,
            align: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _recentSessionRow(RecentSession session) {
    final ratingText = session.rating != null
        ? '⭐ ${session.rating!.toStringAsFixed(1)}'
        : '';
    final dateTimeParts = <String>[
      if (session.dateLabel.isNotEmpty) session.dateLabel,
      if (session.timeLabel != null && session.timeLabel!.isNotEmpty)
        session.timeLabel!,
    ];
    final dateTimeLine = dateTimeParts.join(' · ');
    final metaParts = <String>[
      if (session.category.isNotEmpty) session.category,
      if (session.durationLabel != null && session.durationLabel!.isNotEmpty)
        session.durationLabel!,
    ];
    final metaLine = metaParts.join(' · ');

    return Padding(
      padding: EdgeInsets.only(bottom: 10.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CustomText(
                  text: dateTimeLine.isNotEmpty
                      ? dateTimeLine
                      : session.category,
                  fontSize: FontConstants.font_14,
                  weight: FontWeightConstants.medium,
                  color: CounselorBookingDesignTokens.titleDark,
                  maxlines: 1,
                ),
                if (metaLine.isNotEmpty) ...[
                  SizedBox(height: 2.h),
                  CustomText(
                    text: metaLine,
                    fontSize: FontConstants.font_12,
                    color: CounselorBookingDesignTokens.labelGrey,
                    maxlines: 1,
                  ),
                ],
              ],
            ),
          ),
          if (ratingText.isNotEmpty)
            CustomText(
              text: ratingText,
              fontSize: FontConstants.font_14,
              color: CounselorBookingDesignTokens.titleDark,
            ),
        ],
      ),
    );
  }

  Widget _actionButton({
    required String label,
    required Color backgroundColor,
    required Color textColor,
    VoidCallback? onTap,
  }) {
    return Material(
      color: backgroundColor.withValues(alpha: onTap == null ? 0.5 : 1),
      borderRadius: BorderRadius.circular(8.r),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8.r),
        child: Container(
          height: 36.h,
          alignment: Alignment.center,
          child: CustomText(
            text: label,
            fontSize: FontConstants.font_14,
            color: textColor,
          ),
        ),
      ),
    );
  }
}
