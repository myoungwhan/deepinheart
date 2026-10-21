import 'package:deepinheart/views/ui_helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

/// Intercepts Android/iOS back on root tab screens.
///
/// First back within the window is silent. A second back within 2 seconds
/// shows the exit confirmation dialog.
class RootTabExitScope extends StatefulWidget {
  final Widget child;

  const RootTabExitScope({super.key, required this.child});

  @override
  State<RootTabExitScope> createState() => _RootTabExitScopeState();
}

class _RootTabExitScopeState extends State<RootTabExitScope> {
  static const _backPressWindow = Duration(seconds: 2);

  DateTime? _lastBackPressTime;

  void _handleBackPress() {
    final now = DateTime.now();
    if (_lastBackPressTime != null &&
        now.difference(_lastBackPressTime!) <= _backPressWindow) {
      _lastBackPressTime = null;
      _showExitDialog();
      return;
    }

    _lastBackPressTime = now;
  }

  void _showExitDialog() {
    UIHelper.showDialogOk(
      context,
      title: 'Exit app title'.tr,
      message: 'Do you want to exit the App'.tr,
      cancelText: 'No'.tr,
      confirmText: 'Yes'.tr,
      onConfirm: () {
        Get.back();
        SystemNavigator.pop();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBackPress();
      },
      child: widget.child,
    );
  }
}
