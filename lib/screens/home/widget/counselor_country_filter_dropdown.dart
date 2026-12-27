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

/// Compact country filter for the Available Counselors title row.
class CounselorCountryFilterDropdown extends StatefulWidget {
  const CounselorCountryFilterDropdown({Key? key}) : super(key: key);

  @override
  State<CounselorCountryFilterDropdown> createState() =>
      _CounselorCountryFilterDropdownState();
}

class _CounselorCountryFilterDropdownState
    extends State<CounselorCountryFilterDropdown> {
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

  @override
  Widget build(BuildContext context) {
    final selected = context.watch<ServiceProvider>().selectedCountryIso;
    final label = (selected == null || selected.isEmpty) ? 'All'.tr : selected;

    return PopupMenuButton<String?>(
      tooltip: 'All countries'.tr,
      padding: EdgeInsets.zero,
      offset: Offset(0, 28.h),
      onSelected: (value) {
        context.read<ServiceProvider>().setSelectedCountry(value);
      },
      itemBuilder: (context) {
        return [
          PopupMenuItem<String?>(
            value: null,
            child: _menuRow(
              context,
              title: 'All'.tr,
              selected: selected == null || selected.isEmpty,
            ),
          ),
          if (_loading)
            PopupMenuItem<String?>(
              enabled: false,
              child: SizedBox(
                height: 24.h,
                child: const Center(
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
            ),
          ..._countries.map(
            (country) => PopupMenuItem<String?>(
              value: country['code'],
              child: _menuRow(
                context,
                title: '${country['code']}  ${country['name']}',
                selected: selected == country['code'],
              ),
            ),
          ),
        ];
      },
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8.r),
          border: Border.all(
            color: context.borderThemeColor(const Color(0xFFE5E7EB)),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomText(
              text: label,
              fontSize: FontConstants.font_12,
              weight: FontWeightConstants.medium,
              color: context.textSecondaryColor(const Color(0xFF6B7280)),
            ),
            SizedBox(width: 2.w),
            Icon(
              Icons.keyboard_arrow_down,
              size: 16.w,
              color: context.textSecondaryColor(const Color(0xFF6B7280)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menuRow(
    BuildContext context, {
    required String title,
    required bool selected,
  }) {
    return Row(
      children: [
        Expanded(
          child: CustomText(
            text: title,
            fontSize: FontConstants.font_13,
            weight: selected
                ? FontWeightConstants.semiBold
                : FontWeightConstants.regular,
          ),
        ),
        if (selected)
          Icon(Icons.check, size: 16.w, color: primaryColor),
      ],
    );
  }
}
