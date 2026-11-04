import 'package:deepinheart/Controller/Viewmodel/loading_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:deepinheart/Controller/Viewmodel/api_client.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:deepinheart/screens/auth/login_View.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_appbar.dart';
import 'package:deepinheart/views/custom_button.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/custom_textfiled.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:provider/provider.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({Key? key}) : super(key: key);

  @override
  _ForgotPasswordScreenState createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  TextEditingController emailController = TextEditingController();
  GlobalKey<FormState> formKey = GlobalKey<FormState>();

  String _mapApiErrorMessage(String message) {
    const knownKeys = {
      'No account found with this email address.',
      'Please enter a valid email address.',
      'Please enter your email address.',
      'Unable to send password reset email. Please try again later.',
      'Password reset link sent successfully.',
    };

    if (knownKeys.contains(message)) {
      return message.tr;
    }

    return message;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        UIHelper.hideKeyboard(context);
      },
      child: Scaffold(
        backgroundColor: context.themed(whiteColor, darkScaffoldColor),
        appBar: customAppBar(
          title: "Forgot password".tr,
          isLogo: false,
          action: [UIHelper.horizontalSpaceMd],
        ),
        body: Container(
          width: Get.width,
          height: Get.height,
          padding: EdgeInsets.symmetric(horizontal: 20.r),
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  CustomText(
                    text: "Please enter your email to reset the password".tr,
                    color: Color(0xff989898),
                    height: 1.5,
                    fontSize: FontConstants.font_14,
                    weight: FontWeightConstants.medium,
                  ),
                  UIHelper.verticalSpaceMd,
                  Customtextfield(
                    required: true,
                    readOnly: false,
                    text: "Your Email".tr,
                    hint: "Enter your email".tr,
                    controller: emailController,
                    keyboard: TextInputType.emailAddress,
                    validator: (value) {
                      final email = value?.trim() ?? '';
                      if (email.isEmpty) {
                        return "Please insert email".tr;
                      }
                      if (!GetUtils.isEmail(email)) {
                        return "Please enter a valid email".tr;
                      }
                      return null;
                    },
                  ),
                  UIHelper.verticalSpaceMd,
                  SizedBox(
                    width: Get.width,
                    child: CustomButton(
                      () async {
                        UIHelper.hideKeyboard(context);
                        if (!formKey.currentState!.validate()) {
                          return;
                        }

                        final email = emailController.text.trim();
                        LoadingProvider provider =
                            context.read<LoadingProvider>();
                        provider.showLoading();

                        try {
                          final response = await ApiClient().request(
                            url: ApiEndPoints.FORGOT_PASSWORD,
                            method: "POST",
                            body: {"email": email},
                            context: context,
                          );

                          provider.hideLoading();

                          final success = response['success'] == true;
                          if (success) {
                            UIHelper.showDialogOk(
                              context,
                              title: "Success".tr,
                              message:
                                  "Password reset link sent successfully.".tr,
                              onOk: () {
                                Get.offAll(() => SignInScreen());
                              },
                            );
                          } else {
                            final message = _mapApiErrorMessage(
                              response['message']?.toString() ??
                                  "Something went wrong. Please try again.",
                            );
                            UIHelper.showBottomFlash(
                              context,
                              title: "Error".tr,
                              message: message,
                              isError: true,
                            );
                          }
                        } on ValidationException catch (e) {
                          provider.hideLoading();

                          final emailErrors = e.errors['email'];
                          String errorMessage;
                          if (emailErrors is List && emailErrors.isNotEmpty) {
                            errorMessage = _mapApiErrorMessage(
                              emailErrors.first.toString(),
                            );
                          } else {
                            errorMessage = "Something went wrong. Please try again.".tr;
                          }

                          UIHelper.showBottomFlash(
                            context,
                            title: "Error".tr,
                            message: errorMessage,
                            isError: true,
                          );
                        } catch (e) {
                          provider.hideLoading();

                          // ApiClient throws Exception(apiMessage) on 500 — surface it.
                          String errorMessage =
                              "Something went wrong. Please try again.".tr;
                          final raw = e.toString();
                          const mailFail =
                              'Unable to send password reset email. Please try again later.';
                          if (raw.contains(mailFail)) {
                            errorMessage = mailFail.tr;
                          } else if (e is Exception) {
                            final cleaned = raw
                                .replaceFirst(RegExp(r'^Exception:\s*'), '')
                                .trim();
                            if (cleaned.isNotEmpty &&
                                cleaned != 'Unknown error') {
                              errorMessage = _mapApiErrorMessage(cleaned);
                            }
                          }

                          UIHelper.showBottomFlash(
                            context,
                            title: "Error".tr,
                            message: errorMessage,
                            isError: true,
                          );
                        }
                      },
                      text: "Reset Password".tr,
                      textcolor: whiteColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
