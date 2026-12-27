import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Counselor display name with optional grey ISO alpha-3, e.g. `c3test (KOR)`.
class CounselorNameWithCountry extends StatelessWidget {
  final String name;
  final String countryIso;
  final double? fontSize;
  final FontWeight? weight;
  final int maxLines;
  final Color? nameColor;

  const CounselorNameWithCountry({
    Key? key,
    required this.name,
    required this.countryIso,
    this.fontSize,
    this.weight,
    this.maxLines = 1,
    this.nameColor,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final iso = countryIso.trim().toUpperCase();
    final resolvedFontSize = fontSize ?? FontConstants.font_16;
    final resolvedWeight = weight ?? FontWeightConstants.medium;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: CustomText(
            text: name,
            fontSize: resolvedFontSize,
            weight: resolvedWeight,
            maxlines: maxLines,
            color: nameColor,
          ),
        ),
        if (iso.isNotEmpty) ...[
          SizedBox(width: 4.w),
          CustomText(
            text: '($iso)',
            fontSize: FontConstants.font_12,
            weight: FontWeightConstants.regular,
            color: context.textSecondaryColor(const Color(0xFF9CA3AF)),
            maxlines: 1,
          ),
        ],
      ],
    );
  }
}
