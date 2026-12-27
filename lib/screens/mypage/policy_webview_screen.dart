import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// In-app browser for Terms / Privacy / Marketing policy pages.
class PolicyWebViewScreen extends StatefulWidget {
  final String title;
  final String url;

  const PolicyWebViewScreen({
    super.key,
    required this.title,
    required this.url,
  });

  @override
  State<PolicyWebViewScreen> createState() => _PolicyWebViewScreenState();
}

class _PolicyWebViewScreenState extends State<PolicyWebViewScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _controller =
        WebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setBackgroundColor(Colors.white)
          ..setNavigationDelegate(
            NavigationDelegate(
              onPageStarted: (_) {
                if (mounted) {
                  setState(() {
                    _isLoading = true;
                    _hasError = false;
                  });
                }
              },
              onPageFinished: (_) {
                if (mounted) setState(() => _isLoading = false);
              },
              onWebResourceError: (error) {
                if (error.isForMainFrame ?? true) {
                  if (mounted) {
                    setState(() {
                      _hasError = true;
                      _isLoading = false;
                    });
                  }
                }
              },
            ),
          )
          ..loadRequest(Uri.parse(widget.url));
  }

  Future<void> _reload() async {
    setState(() {
      _hasError = false;
      _isLoading = true;
    });
    await _controller.loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 18, color: darkGrey),
          onPressed: () => Get.back(),
        ),
        title: CustomText(
          text: widget.title,
          fontSize: FontConstants.font_16,
          weight: FontWeightConstants.semiBold,
          color: darkGrey,
        ),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          if (!_hasError) WebViewWidget(controller: _controller),
          if (_hasError)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CustomText(
                      text: 'Unable to load page. Please try again.'.tr,
                      fontSize: FontConstants.font_14,
                      color: hintColor,
                     // textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: _reload,
                      child: Text('Retry'.tr),
                    ),
                  ],
                ),
              ),
            ),
          if (_isLoading && !_hasError)
            const LinearProgressIndicator(
              minHeight: 2,
              color: primaryColor,
              backgroundColor: Color(0xFFE5E7EB),
            ),
        ],
      ),
    );
  }
}
