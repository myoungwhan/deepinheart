import 'dart:convert';

import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:deepinheart/screens/calls/models/chat_message.dart';
import 'package:deepinheart/screens/calls/widgets/chat_ended_footer.dart';
import 'package:deepinheart/screens/calls/widgets/chat_history_banner.dart';
import 'package:deepinheart/screens/calls/widgets/chat_messages_list.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

/// Read-only chat history for completed consultations.
class ChatHistoryScreen extends StatefulWidget {
  final String counselorName;
  final int appointmentId;
  final bool isCounselor;
  final int? counselorId;

  const ChatHistoryScreen({
    super.key,
    required this.counselorName,
    required this.appointmentId,
    required this.isCounselor,
    this.counselorId,
  });

  @override
  State<ChatHistoryScreen> createState() => _ChatHistoryScreenState();
}

class _ChatHistoryScreenState extends State<ChatHistoryScreen> {
  final ScrollController _scrollController = ScrollController();
  List<ChatMessage> _messages = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchMessages();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchMessages() async {
    try {
      final userViewModel = Provider.of<UserViewModel>(context, listen: false);
      final token = userViewModel.userModel?.data.token;

      if (token == null || token.isEmpty) {
        if (mounted) {
          setState(() => _isLoading = false);
        }
        return;
      }

      final response = await http.get(
        Uri.parse('${ApiEndPoints.BASE_URL}messages/${widget.appointmentId}'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data'] != null) {
          final messagesData = data['data'] as List<dynamic>;
          final currentUserId = userViewModel.userModel?.data.id;

          if (mounted) {
            setState(() {
              _messages = ChatMessageParser.fromApiData(
                messagesData,
                isCounselor: widget.isCounselor,
                currentUserId: currentUserId,
              );
              _isLoading = false;
            });
            _scrollToBottom();
          }
          return;
        }
      }
    } catch (e) {
      debugPrint('Error fetching chat history: $e');
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.themed(
        const Color(0xFFF5F5F5),
        darkScaffoldColor,
      ),
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 1,
        shadowColor: Colors.grey.withOpacity(0.3),
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: context.themed(Colors.black87, Colors.white),
            size: 24.w,
          ),
          onPressed: () => Get.back(),
        ),
        centerTitle: true,
        title: Column(
          children: [
            CustomText(
              text: widget.counselorName,
              fontSize: FontConstants.font_18,
              weight: FontWeightConstants.semiBold,
              color: context.themed(Colors.black87, Colors.white),
            ),
            SizedBox(height: 4.h),
            CustomText(
              text: 'Chat History'.tr,
              fontSize: FontConstants.font_13,
              weight: FontWeightConstants.regular,
              color: context.themed(Colors.blue.shade700, Colors.blue.shade200),
            ),
          ],
        ),
      ),
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
              ),
            )
          : Column(
              children: [
                const ChatHistoryBanner(),
                Expanded(
                  child: ChatMessagesList(
                    messages: _messages,
                    scrollController: _scrollController,
                    isCounselor: widget.isCounselor,
                    partnerName: widget.counselorName,
                  ),
                ),
                const ChatEndedFooter(),
              ],
            ),
    );
  }
}
