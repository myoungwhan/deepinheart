import 'package:auto_size_text/auto_size_text.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:deepinheart/main.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class SubCategoryChip extends StatelessWidget {
  final String text;
  final Color color;
  final bool isHaveCircle;
  final img;
  final double? fontSize;
  final double? iconSize;
  final double? height;
  SubCategoryChip({
    Key? key,
    required this.text,
    required this.color,
    this.img,
    this.isHaveCircle = false,
    this.fontSize,
    this.iconSize,
    this.height,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return IntrinsicWidth(
      child: Container(
        height: height,
        padding: EdgeInsets.symmetric(horizontal: 12.sp, vertical: 6.sp),
        decoration: BoxDecoration(
          color: isMainDark ? color : color.withAlpha(20),
          borderRadius: BorderRadius.circular(25.r),
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Avatar/Icon
              if (img != null && img != "" && img != "null")
                Container(
                  margin: EdgeInsets.only(right: 6.w),
                  child: CachedNetworkImage(
                    imageUrl: img,
                    width: iconSize ?? 15.w,
                    height: iconSize ?? 15.w,
                    fit: BoxFit.cover,
                  ),
                )
              else if (isHaveCircle)
                Container(
                  margin: EdgeInsets.only(right: 6.w),
                  width: 10.w,
                  height: 10.w,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isMainDark ? Colors.white : color,
                  ),
                ),

              // Text
              CustomText(
                text: text,
                color: isMainDark ? Colors.white : color,
                fontSize: fontSize ?? FontConstants.font_11,
                weight: FontWeightConstants.regular,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SubCategoryChipCategory extends StatelessWidget {
  final String text;
  final Color color;

  final String? img;
  final bool isHaveCircle;
  final double? fontSize;
  final double? iconSize;
  final double? height;
  final bool? isBackgroundDark;
  final Color? borderColor;
  final Color? textColor;
  final int? maxLines;
  final double? maxWidth;
  final bool isCompact;
  final bool shrinkWrap;

  SubCategoryChipCategory({
    Key? key,
    required this.text,
    required this.color,
    this.img,
    this.isHaveCircle = false,
    this.fontSize,
    this.iconSize,
    this.height,
    this.isBackgroundDark,
    this.borderColor,
    this.textColor,
    this.maxLines,
    this.maxWidth,
    this.isCompact = false,
    this.shrinkWrap = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Pastel background (faded color)
    final bg =
        isBackgroundDark != null
            ? color
            : isMainDark
            ? Color(0xff2C2C2E)
            : color.withOpacity(0.12);

    final hasIcon = img != null && img!.isNotEmpty && img != 'null';
    final resolvedIconSize = iconSize ?? (shrinkWrap ? 28.w : 22.w);
    final iconTextGap = shrinkWrap ? 1.w : 2.w;

    final chipContent = Row(
      mainAxisSize: shrinkWrap ? MainAxisSize.min : MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisAlignment:
          shrinkWrap ? MainAxisAlignment.start : MainAxisAlignment.center,
      children: [
        if (hasIcon)
          SizedBox(
            width: resolvedIconSize,
            height: resolvedIconSize,
            child: CachedNetworkImage(
              imageUrl: img!,
              fit: BoxFit.contain,
            ),
          )
        else if (isHaveCircle)
          Container(
            width: 10.w,
            height: 10.w,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
        if (hasIcon || isHaveCircle) SizedBox(width: iconTextGap),
        if (shrinkWrap)
          AutoSizeText(
            text,
            maxLines: maxLines ?? 1,
            minFontSize: _safeMinFontSize(8),
            maxFontSize: _safeMaxFontSize(
              fontSize ?? FontConstants.font_11,
              8,
            ),
            stepGranularity: 1,
            textAlign: TextAlign.start,
            style: TextStyle(
              color:
                  isBackgroundDark != null
                      ? Colors.white
                      : textColor ?? color,
              fontWeight: FontWeightConstants.medium,
            ),
          )
        else
          Expanded(
            child: AutoSizeText(
              text,
              maxLines: maxLines ?? 2,
              minFontSize: _safeMinFontSize(8),
              maxFontSize: _safeMaxFontSize(
                fontSize ?? FontConstants.font_11,
                8,
              ),
              stepGranularity: 1,
              textAlign: TextAlign.center,
              style: TextStyle(
                color:
                    isBackgroundDark != null
                        ? Colors.white
                        : textColor ?? color,
                fontWeight: FontWeightConstants.medium,
              ),
            ),
          ),
      ],
    );

    return Container(
      width: shrinkWrap ? null : (maxWidth ?? double.infinity),
      height: height,
      padding: EdgeInsets.only(
        left: shrinkWrap ? 8.w : 10.sp,
        right: shrinkWrap ? 10.w : 10.sp,
        top: isCompact ? 2.sp : 5.sp,
        bottom: isCompact ? 2.sp : 5.sp,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(28.r),
        border: borderColor != null ? Border.all(color: borderColor!) : null,
      ),
      child: shrinkWrap ? chipContent : Center(child: chipContent),
    );
  }

  double _safeMinFontSize(double min) => min.roundToDouble();

  double _safeMaxFontSize(double preferred, double min) {
    final max = preferred.roundToDouble();
    final safeMin = min.roundToDouble();
    return max < safeMin ? safeMin : max;
  }
}

class toxinCategoryChip extends StatelessWidget {
  final String text;
  final Color color;

  final String? img;
  final bool isHaveCircle;
  final double? fontSize;
  final double? iconSize;
  final double? height;
  final bool? isBackgroundDark;
  final Color? borderColor;
  final Color? textColor;

  toxinCategoryChip({
    Key? key,
    required this.text,
    required this.color,
    this.img,
    this.isHaveCircle = false,
    this.fontSize,
    this.iconSize,
    this.height,
    this.isBackgroundDark,
    this.borderColor,
    this.textColor,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Pastel background (faded color)
    final bg =
        isBackgroundDark != null
            ? color
            : isMainDark
            ? Color(0xff2C2C2E)
            : color.withOpacity(0.12);

    return Container(
      height: height,
      padding: EdgeInsets.symmetric(horizontal: 10.sp, vertical: 5.sp),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(28.r),
        border: borderColor != null ? Border.all(color: borderColor!) : null,
      ),
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.max,
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            // Icon / avatar
            if (img != null && img!.isNotEmpty && img != 'null')
              ClipOval(
                child: CachedNetworkImage(
                  imageUrl: img!,
                  width: iconSize ?? 25.w,
                  height: iconSize ?? 25.w,
                  fit: BoxFit.cover,
                ),
              ),
            // Text area — allow wrapping up to 2 lines and shrink when necessary
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // Use a simple Text with maxLines=2 and overflow ellipsis
                  // For consistent look we use your CustomText if preferred.
                  return CustomText(
                    text: text,
                    fontSize: fontSize ?? FontConstants.font_10,
                    maxlines: 2,
                    color:
                        isBackgroundDark != null
                            ? Colors.white
                            : textColor ?? color,
                    weight: FontWeightConstants.regular,
                    align: TextAlign.center,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
