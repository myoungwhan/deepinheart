import 'package:deepinheart/Controller/Viewmodel/api_client.dart';
import 'package:deepinheart/Controller/Viewmodel/loading_provider.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_appbar.dart';
import 'package:deepinheart/views/custom_button.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/custom_textfiled.dart';
import 'package:deepinheart/views/custom_textfieldphone.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl_phone_field/phone_number.dart';
import 'package:provider/provider.dart';

class FindIdScreen extends StatefulWidget {
  const FindIdScreen({Key? key, this.role}) : super(key: key);

  /// Optional login tab role (`user` / `counselor`) to narrow search.
  final String? role;

  @override
  State<FindIdScreen> createState() => _FindIdScreenState();
}

class _FindIdScreenState extends State<FindIdScreen> {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();

  String countryCode = '82';
  List<Map<String, dynamic>> foundAccounts = [];
  bool searched = false;

  String _mapApiErrorMessage(String message) {
    const knownKeys = {
      'Please enter your name.',
      'Please enter your phone number.',
      'No account found with the provided name and phone number.',
      'Account found.',
      'Something went wrong. Please try again.',
    };

    if (knownKeys.contains(message)) {
      return message.tr;
    }

    return message;
  }

  Future<void> _findId() async {
    UIHelper.hideKeyboard(context);
    if (!formKey.currentState!.validate()) {
      return;
    }

    final name = nameController.text.trim();
    final phone = phoneController.text.trim();
    if (name.isEmpty || phone.isEmpty) {
      return;
    }

    final loading = context.read<LoadingProvider>();
    loading.showLoading();
    setState(() {
      searched = false;
      foundAccounts = [];
    });

    try {
      final body = <String, dynamic>{
        'name': name,
        'phone': phone,
        'country_code': countryCode,
      };
      if (widget.role != null && widget.role!.isNotEmpty) {
        body['role'] = widget.role;
      }

      final response = await ApiClient().request(
        url: ApiEndPoints.FIND_ID,
        method: 'POST',
        body: body,
        context: context,
      );

      loading.hideLoading();

      if (response['success'] == true) {
        final data = response['data'];
        final accounts = <Map<String, dynamic>>[];
        if (data is Map && data['accounts'] is List) {
          for (final item in data['accounts'] as List) {
            if (item is Map) {
              accounts.add(Map<String, dynamic>.from(item));
            }
          }
        }

        setState(() {
          searched = true;
          foundAccounts = accounts;
        });

        if (accounts.isEmpty) {
          UIHelper.showBottomFlash(
            context,
            title: 'Error'.tr,
            message:
                'No account found with the provided name and phone number.'.tr,
            isError: true,
          );
        }
      } else {
        setState(() {
          searched = true;
          foundAccounts = [];
        });
        UIHelper.showBottomFlash(
          context,
          title: 'Error'.tr,
          message: _mapApiErrorMessage(
            response['message']?.toString() ??
                'Something went wrong. Please try again.',
          ),
          isError: true,
        );
      }
    } on ValidationException catch (e) {
      loading.hideLoading();
      setState(() {
        searched = true;
        foundAccounts = [];
      });

      String errorMessage = 'Something went wrong. Please try again.'.tr;
      final nameErrors = e.errors['name'];
      final phoneErrors = e.errors['phone'];
      if (nameErrors is List && nameErrors.isNotEmpty) {
        errorMessage = _mapApiErrorMessage(nameErrors.first.toString());
      } else if (phoneErrors is List && phoneErrors.isNotEmpty) {
        errorMessage = _mapApiErrorMessage(phoneErrors.first.toString());
      }

      UIHelper.showBottomFlash(
        context,
        title: 'Error'.tr,
        message: errorMessage,
        isError: true,
      );
    } catch (e) {
      loading.hideLoading();
      setState(() {
        searched = true;
        foundAccounts = [];
      });

      String errorMessage = 'Something went wrong. Please try again.'.tr;
      final raw = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '').trim();
      if (raw.contains(
        'No account found with the provided name and phone number.',
      )) {
        errorMessage =
            'No account found with the provided name and phone number.'.tr;
      } else if (raw.isNotEmpty && raw != 'Unknown error') {
        errorMessage = _mapApiErrorMessage(raw);
      }

      UIHelper.showBottomFlash(
        context,
        title: 'Error'.tr,
        message: errorMessage,
        isError: true,
      );
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => UIHelper.hideKeyboard(context),
      child: Scaffold(
        backgroundColor: context.themed(whiteColor, darkScaffoldColor),
        appBar: customAppBar(
          title: 'Find ID'.tr,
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
                    text:
                        'Enter the name and phone number used at registration to find your email (ID).'
                            .tr,
                    color: const Color(0xff989898),
                    height: 1.5,
                    fontSize: FontConstants.font_14,
                    weight: FontWeightConstants.medium,
                  ),
                  UIHelper.verticalSpaceMd,
                  Customtextfield(
                    required: true,
                    readOnly: false,
                    text: 'Name'.tr,
                    hint: 'Enter your name'.tr,
                    controller: nameController,
                    keyboard: TextInputType.name,
                    validator: (value) {
                      if ((value?.trim() ?? '').isEmpty) {
                        return 'Please enter your name'.tr;
                      }
                      return null;
                    },
                  ),
                  UIHelper.verticalSpaceSm,
                  CustomTextFieldPhone(
                    required: true,
                    text: 'Mobile Number'.tr,
                    hint: 'Enter your mobile number'.tr,
                    controller: phoneController,
                    keyboard: TextInputType.phone,
                    validator: (PhoneNumber? value) {
                      final number = value?.number.trim() ?? phoneController.text.trim();
                      if (number.isEmpty) {
                        return 'Please enter your mobile number'.tr;
                      }
                      return null;
                    },
                    onChanged: (PhoneNumber data) {
                      countryCode = data.countryCode;
                      phoneController.text = data.number;
                    },
                  ),
                  UIHelper.verticalSpaceMd,
                  SizedBox(
                    width: Get.width,
                    child: CustomButton(
                      _findId,
                      text: 'Find ID'.tr,
                      textcolor: whiteColor,
                    ),
                  ),
                  if (searched && foundAccounts.isNotEmpty) ...[
                    UIHelper.verticalSpaceL,
                    Align(
                      alignment: Alignment.centerLeft,
                      child: CustomText(
                        text: 'Your registered email (ID)'.tr,
                        isSemibold: true,
                        fontSize: FontConstants.font_14,
                      ),
                    ),
                    UIHelper.verticalSpaceSm,
                    ...foundAccounts.map((account) {
                      final email = account['email']?.toString() ?? '';
                      final role = account['role']?.toString() ?? '';
                      final registeredAt =
                          account['registered_at']?.toString() ?? '';
                      final roleLabel =
                          role == 'counselor'
                              ? 'Counselor'.tr
                              : 'Regular User'.tr;

                      return Container(
                        width: double.infinity,
                        margin: EdgeInsets.only(bottom: 10.h),
                        padding: EdgeInsets.all(14.r),
                        decoration: BoxDecoration(
                          color: context.themed(
                            Colors.grey.withOpacity(0.08),
                            Colors.white10,
                          ),
                          borderRadius: BorderRadius.circular(10.r),
                          border: Border.all(
                            color: primaryColor.withOpacity(0.25),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: CustomText(
                                    text: email,
                                    isSemibold: true,
                                    fontSize: FontConstants.font_16,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Copy'.tr,
                                  onPressed: () async {
                                    await Clipboard.setData(
                                      ClipboardData(text: email),
                                    );
                                    UIHelper.showBottomFlash(
                                      context,
                                      title: '',
                                      message: 'Copied'.tr,
                                      isError: false,
                                    );
                                  },
                                  icon: Icon(
                                    Icons.copy,
                                    size: 18.sp,
                                    color: primaryColor,
                                  ),
                                ),
                              ],
                            ),
                            CustomText(
                              text: roleLabel,
                              fontSize: FontConstants.font_12,
                              color: const Color(0xff989898),
                            ),
                            if (registeredAt.isNotEmpty)
                              CustomText(
                                text: '${'Join date'.tr}: $registeredAt',
                                fontSize: FontConstants.font_12,
                                color: const Color(0xff989898),
                              ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
