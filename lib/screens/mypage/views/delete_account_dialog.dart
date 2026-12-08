import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_button.dart';
import 'package:deepinheart/views/custom_textfiled.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/ui_helpers.dart';

class DeleteAccountDialog extends StatefulWidget {
  final Future<Map<String, dynamic>> Function({
    required String password,
    required bool confirm,
  })
  onWithdraw;

  /// Social-login users never know the random server password — skip password field.
  final bool isSocialAccount;

  const DeleteAccountDialog({
    Key? key,
    required this.onWithdraw,
    this.isSocialAccount = false,
  }) : super(key: key);

  @override
  _DeleteAccountDialogState createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  final _formKey = GlobalKey<FormState>();
  final _passwordCtrl = TextEditingController();
  bool _agreed = false;
  bool _loading = false;
  String? _errorText;

  @override
  void dispose() {
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    FocusScope.of(context).unfocus();

    if (!widget.isSocialAccount) {
      if (!_formKey.currentState!.validate()) return;
    }
    if (!_agreed) {
      setState(() {
        _errorText = 'You must agree before withdrawal'.tr;
      });
      return;
    }

    setState(() {
      _loading = true;
      _errorText = null;
    });

    try {
      final result = await widget.onWithdraw(
        password: _passwordCtrl.text,
        confirm: _agreed,
      );
      final ok = result['success'] == true;
      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pop(true);
        return;
      }

      final raw = result['message'];
      String message = 'Failed to delete account. Please try again.'.tr;
      if (raw is String && raw.trim().isNotEmpty) {
        message = raw;
      } else if (raw is Map && raw.isNotEmpty) {
        final first = raw.values.first;
        if (first is List && first.isNotEmpty) {
          message = first.first.toString();
        } else {
          message = first.toString();
        }
      }

      setState(() => _errorText = message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorText = 'Failed to delete account. Please try again.'.tr;
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      titlePadding: EdgeInsets.fromLTRB(24, 24, 24, 0),
      insetPadding: EdgeInsets.symmetric(horizontal: 15),
      title: Column(
        children: [
          CustomText(
            text: 'Membership withdrawal'.tr,
            fontSize: 18,
            weight: FontWeight.w600,
            color: context.textPrimaryColor,
          ),
          UIHelper.verticalSpaceSm,
          CustomText(
            text:
                'All your personal information is deleted and cannot be recovered when you withdraw.'
                    .tr,
            fontSize: 14,
            weight: FontWeight.w400,
            color: context.textSecondaryColor(Colors.grey[700]!),
            align: TextAlign.center,
          ),
        ],
      ),
      contentPadding: EdgeInsets.fromLTRB(24, 16, 24, 0),
      content: SizedBox(
        width: Get.width * 0.8,
        child: SingleChildScrollView(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.themed(
                    Color(0xFFFFEBEB),
                    Colors.red.withOpacity(0.15),
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomText(
                      text: '• All coins and coupons are destroyed.'.tr,
                      fontSize: 14,
                      weight: FontWeight.w400,
                      color: Colors.red,
                    ),
                    UIHelper.verticalSpaceSm,
                    CustomText(
                      text:
                          '• Consultation history and payment information will be deleted.'
                              .tr,
                      fontSize: 14,
                      weight: FontWeight.w400,
                      color: Colors.red,
                    ),
                    UIHelper.verticalSpaceSm5,
                    CustomText(
                      text:
                          '• The connected social account information is deleted.'
                              .tr,
                      fontSize: 14,
                      weight: FontWeight.w400,
                      color: Colors.red,
                    ),
                  ],
                ),
              ),
              UIHelper.verticalSpaceMd,
              if (!widget.isSocialAccount)
                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CustomText(
                        text: 'verify password'.tr,
                        fontSize: 14,
                        weight: FontWeight.w500,
                        color: context.themed(Colors.black87, Colors.white),
                      ),
                      UIHelper.verticalSpaceSm5,
                      Customtextfield(
                        controller: _passwordCtrl,
                        required: true,
                        hint: 'Enter your password'.tr,
                        text: '',
                        prefix: Icon(Icons.lock_outline),
                        isObscure: true,
                        showPasswordToggle: true,
                        validator:
                            (v) =>
                                v == null || v.isEmpty
                                    ? 'Please enter password'.tr
                                    : null,
                      ),
                    ],
                  ),
                )
              else
                CustomText(
                  text:
                      'Social login accounts can withdraw without a password after confirming below.'
                          .tr,
                  fontSize: 13,
                  weight: FontWeight.w400,
                  color: context.textSecondaryColor(Colors.grey[700]!),
                  align: TextAlign.left,
                ),
              if (_errorText != null) ...[
                UIHelper.verticalSpaceSm,
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: CustomText(
                    text: _errorText!,
                    fontSize: 13,
                    weight: FontWeight.w500,
                    color: Colors.red.shade700,
                  ),
                ),
              ],
              UIHelper.verticalSpaceMd,
              Row(
                children: [
                  Checkbox(
                    value: _agreed,
                    onChanged:
                        _loading
                            ? null
                            : (v) => setState(() {
                              _agreed = v ?? false;
                              if (_agreed) _errorText = null;
                            }),
                  ),
                  Expanded(
                    child: CustomText(
                      text:
                          'We have confirmed the above and agree to withdraw.'
                              .tr,
                      fontSize: 14,
                      weight: FontWeight.w400,
                      color: context.themed(Colors.black87, Colors.white),
                    ),
                  ),
                ],
              ),
              UIHelper.verticalSpaceMd,
              Row(
                children: [
                  Expanded(
                    child: CustomButton(
                      _loading
                          ? null
                          : () {
                            Navigator.of(context).pop(false);
                          },
                      text: 'cancellation'.tr,
                      isCancelButton: true,
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: CustomButton(
                      _loading ? null : _submit,
                      text: _loading ? '' : 'Withdrawal'.tr,
                      isDisable: _loading,
                      child:
                          _loading
                              ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                              : null,
                    ),
                  ),
                ],
              ),
              UIHelper.verticalSpaceMd,
            ],
          ),
        ),
      ),
    );
  }
}
