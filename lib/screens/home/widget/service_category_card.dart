import 'package:auto_size_text/auto_size_text.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:deepinheart/Controller/Model/texnomy_model.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/main.dart';
import 'package:deepinheart/services/translation_service.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class ServiceCategoryCard extends StatefulWidget {
  final Category model;
  final bool isActive;
  final callBack;
  final double? fSize;
  ServiceCategoryCard({
    required this.model,
    required this.isActive,
    this.callBack,
    this.fSize,
    Key? key,
  }) : super(key: key);

  @override
  State<ServiceCategoryCard> createState() => _ServiceCategoryCardState();
}

class _ServiceCategoryCardState extends State<ServiceCategoryCard> {
  TranslationService translationService = TranslationService();
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        setState(() {
          widget.callBack(widget.model);
        });
      },
      child: Card(
        elevation: 0.5,
        color: isMainDark ? Colors.white : null,
        shape: RoundedRectangleBorder(
          side:
              !widget.isActive
                  ? BorderSide.none
                  : BorderSide(width: 0.5, color: primaryColor),

          borderRadius: BorderRadius.circular(5.r),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(10),
                  topRight: Radius.circular(10),
                ),
                child: CachedNetworkImage(
                  imageUrl: widget.model.image,
                  width: double.infinity,
                  height: double.infinity,
                  fit: BoxFit.cover,
                  memCacheWidth: 400,
                  errorWidget: (context, url, error) => Container(
                    color: Colors.grey.shade200,
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.image_not_supported_outlined,
                      color: Colors.grey.shade500,
                      size: 28,
                    ),
                  ),
                  placeholder: (context, url) => Container(
                    color: Colors.grey.shade100,
                  ),
                ),
              ),
            ),

            Padding(
              padding: EdgeInsets.symmetric(horizontal: 5, vertical: 7),
              child: SizedBox(
                height: 34.h,
                width: double.infinity,
                child: Center(
                  child: AutoSizeText(
                    widget.model.name,
                    maxLines: 2,
                    minFontSize: _safeMinFontSize(9),
                    maxFontSize: _safeMaxFontSize(
                      widget.fSize ?? FontConstants.font_16,
                      9,
                    ),
                    stepGranularity: 1,
                    textAlign: TextAlign.center,
                    wrapWords: true,
                    style: TextStyle(
                      fontWeight: FontWeightConstants.medium,
                      color: isMainDark ? Colors.black : Colors.black,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _safeMinFontSize(double min) => min.roundToDouble();

  double _safeMaxFontSize(double preferred, double min) {
    final max = preferred.roundToDouble();
    final safeMin = min.roundToDouble();
    return max < safeMin ? safeMin : max;
  }
}
