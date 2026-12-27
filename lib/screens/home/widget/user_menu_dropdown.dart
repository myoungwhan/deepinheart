import 'dart:convert';

import 'package:deepinheart/Controller/Viewmodel/service_provider.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

class UserMenuDropdown extends StatefulWidget {
  const UserMenuDropdown({Key? key}) : super(key: key);

  @override
  State<UserMenuDropdown> createState() => _UserMenuDropdownState();
}

class _UserMenuDropdownState extends State<UserMenuDropdown> {
  List<Map<String, String>> _countries = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadCountries();
  }

  Future<void> _loadCountries() async {
    try {
      final token = context.read<UserViewModel>().userModel?.data.token ?? '';
      final response = await http.get(
        Uri.parse('${ApiEndPoints.BASE_URL}counselor-countries'),
        headers: {
          'Accept': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final raw = body['data'];
        if (raw is List) {
          _countries = raw
              .whereType<Map>()
              .map((row) {
                final code = (row['code'] ?? '').toString().toUpperCase();
                final name = (row['name'] ?? '').toString();
                return {'code': code, 'name': name};
              })
              .where((row) => row['code']!.isNotEmpty)
              .toList();
        }
      }
    } catch (_) {}
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _select(String? code) async {
    Get.back();
    await context.read<ServiceProvider>().setSelectedCountry(code);
  }

  @override
  Widget build(BuildContext context) {
    final selected = context.watch<ServiceProvider>().selectedCountryIso;
    return Dialog(
      backgroundColor: Colors.transparent,
      alignment: Alignment.topCenter,
      insetPadding: EdgeInsets.only(
        top: 60.h,
        right: 16.w,
        left: Get.width - 240.w,
      ),
      child: Container(
        width: 220.w,
        constraints: BoxConstraints(maxHeight: 360.h),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(12.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: _loading
            ? Padding(
                padding: EdgeInsets.all(20.w),
                child: const Center(child: CircularProgressIndicator()),
              )
            : ListView(
                shrinkWrap: true,
                padding: EdgeInsets.symmetric(vertical: 6.h),
                children: [
                  _row(
                    context,
                    title: 'All countries'.tr,
                    selected: selected == null || selected.isEmpty,
                    onTap: () => _select(null),
                  ),
                  if (_countries.isNotEmpty)
                    Divider(
                      height: 1,
                      color: context.borderThemeColor(Colors.grey[200]),
                    ),
                  ..._countries.map(
                    (country) => _row(
                      context,
                      title: '${country['code']}  ${country['name']}',
                      selected: selected == country['code'],
                      onTap: () => _select(country['code']),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _row(
    BuildContext context, {
    required String title,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
        child: Row(
          children: [
            Expanded(
              child: CustomText(
                text: title,
                fontSize: FontConstants.font_14,
                weight: selected
                    ? FontWeightConstants.bold
                    : FontWeightConstants.medium,
                color: context.themed(Colors.black87, Colors.white),
              ),
            ),
            if (selected)
              Icon(Icons.check, size: 18.w, color: primaryColor),
          ],
        ),
      ),
    );
  }
}
