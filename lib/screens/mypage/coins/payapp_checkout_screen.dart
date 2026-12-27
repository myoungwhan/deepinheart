import 'dart:async';

import 'package:deepinheart/views/colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Final outcome of a PayApp checkout, returned via `Get.to<PayAppCheckoutResult>`.
enum PayAppCheckoutResult { success, failed, pending, cancelled }

/// Shows the PayApp payment page and watches the server-side payment status.
///
/// Coins are credited only by the backend after PayApp's callback; this screen
/// just polls [fetchStatus] (returns `pending`, `success`, `failed`, `refunded`).
class PayAppCheckoutScreen extends StatefulWidget {
  final String payUrl;
  final Future<String> Function() fetchStatus;

  /// Best-effort cancel of the PayApp request when the user abandons checkout.
  final Future<void> Function()? onAbandon;

  const PayAppCheckoutScreen({
    super.key,
    required this.payUrl,
    required this.fetchStatus,
    this.onAbandon,
  });

  @override
  State<PayAppCheckoutScreen> createState() => _PayAppCheckoutScreenState();
}

class _PayAppCheckoutScreenState extends State<PayAppCheckoutScreen>
    with WidgetsBindingObserver {
  late final WebViewController _controller;
  Timer? _pollTimer;
  bool _isLoading = true;
  bool _hasError = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller =
        WebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setNavigationDelegate(
            NavigationDelegate(
              onNavigationRequest: _onNavigationRequest,
              onPageStarted: (_) {
                if (mounted) setState(() => _isLoading = true);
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
          ..loadRequest(Uri.parse(widget.payUrl));

    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) => _checkStatus());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from a card/bank app: check right away instead of waiting for the timer.
    if (state == AppLifecycleState.resumed) _checkStatus();
  }

  Future<NavigationDecision> _onNavigationRequest(NavigationRequest request) async {
    final uri = Uri.tryParse(request.url);
    if (uri == null) return NavigationDecision.navigate;

    if (uri.scheme == 'deepinheart' || request.url.contains('/api/payapp/return')) {
      _checkStatus(force: true);
      return uri.scheme == 'deepinheart'
          ? NavigationDecision.prevent
          : NavigationDecision.navigate;
    }

    if (uri.scheme == 'http' ||
        uri.scheme == 'https' ||
        uri.scheme == 'about' ||
        uri.scheme == 'data' ||
        uri.scheme == 'javascript') {
      return NavigationDecision.navigate;
    }

    await _openExternalApp(request.url);
    return NavigationDecision.prevent;
  }

  /// Opens a card/bank/easy-pay app. Handles Android `intent://` URLs manually.
  Future<void> _openExternalApp(String url) async {
    try {
      Uri target = Uri.parse(url);
      String? fallbackPackage;

      if (target.scheme == 'intent') {
        final hashIndex = url.indexOf('#Intent;');
        if (hashIndex > 0) {
          final body = url.substring('intent://'.length, hashIndex);
          final params = url.substring(hashIndex + '#Intent;'.length).split(';');
          String? scheme;
          for (final p in params) {
            if (p.startsWith('scheme=')) scheme = p.substring(7);
            if (p.startsWith('package=')) fallbackPackage = p.substring(8);
          }
          if (scheme != null) target = Uri.parse('$scheme://$body');
        }
      }

      final launched = await launchUrl(
        target,
        mode: LaunchMode.externalNonBrowserApplication,
      );
      if (!launched && fallbackPackage != null) {
        await launchUrl(
          Uri.parse('market://details?id=$fallbackPackage'),
          mode: LaunchMode.externalApplication,
        );
      } else if (!launched) {
        _showAppNotFound();
      }
    } catch (_) {
      _showAppNotFound();
    }
  }

  void _showAppNotFound() {
    Get.snackbar(
      'Payment'.tr,
      'Could not open the payment app. Please install it or choose another payment option.'.tr,
      snackPosition: SnackPosition.TOP,
    );
  }

  Future<void> _checkStatus({bool force = false}) async {
    if (_finished) return;
    try {
      final status = await widget.fetchStatus();
      if (_finished) return;
      if (status == 'success') {
        _finish(PayAppCheckoutResult.success);
      } else if (status == 'failed' || status == 'refunded') {
        _finish(PayAppCheckoutResult.failed);
      }
    } catch (e) {
      debugPrint('PayApp status check failed: $e');
    }
  }

  void _finish(PayAppCheckoutResult result) {
    if (_finished) return;
    _finished = true;
    _pollTimer?.cancel();
    if (mounted) Navigator.of(context).pop(result);
  }

  /// System back: go back in the WebView (e.g. terms page) when possible.
  Future<void> _onSystemBack() async {
    if (_finished) return;
    if (await _controller.canGoBack()) {
      await _controller.goBack();
      return;
    }
    await _leaveAsCancelled();
  }

  /// AppBar X: leave checkout without treating it as a payment failure.
  Future<void> _onClosePressed() async {
    await _leaveAsCancelled();
  }

  Future<void> _leaveAsCancelled() async {
    if (_finished) return;
    // Only promote to success if PayApp already confirmed; never show
    // Payment Failed just because the user pressed back/close.
    try {
      final status = await widget.fetchStatus();
      if (_finished) return;
      if (status == 'success') {
        _finish(PayAppCheckoutResult.success);
        return;
      }
    } catch (e) {
      debugPrint('PayApp status check on leave failed: $e');
    }
    if (_finished) return;
    try {
      await widget.onAbandon?.call();
    } catch (e) {
      debugPrint('PayApp abandon cancel failed: $e');
    }
    if (_finished) return;
    _finish(PayAppCheckoutResult.cancelled);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onSystemBack();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('DeepInHeart Payment System'.tr),
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: _onClosePressed,
          ),
        ),
        body: Stack(
          children: [
            if (!_hasError) WebViewWidget(controller: _controller),
            if (_hasError)
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.wifi_off, size: 48),
                    const SizedBox(height: 12),
                    Text('Failed to load the payment page.'.tr),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _hasError = false;
                          _isLoading = true;
                        });
                        _controller.loadRequest(Uri.parse(widget.payUrl));
                      },
                      child: Text('Retry'.tr),
                    ),
                  ],
                ),
              ),
            if (_isLoading && !_hasError)
              Center(child: CircularProgressIndicator(color: primaryColor)),
          ],
        ),
      ),
    );
  }
}
