import 'package:deepinheart/Controller/Model/coupon_banner_model.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/screens/home/widget/advertisement_slide_carousel.dart';
import 'package:deepinheart/screens/home/widget/advertisement_to_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

/// Section- or category-keyed promo strip(s) from [UserViewModel.advertisements].
///
/// [section] matches API exposure slugs (`fortune`, `counseling`, `home`, `all`).
/// When [categoryId] is set, shows banners for that admin category detail screen.
/// Slide-type ads render in a horizontal carousel; image/text ads stack vertically.
class SectionPromoBanners extends StatelessWidget {
  final String section;
  final int? categoryId;

  const SectionPromoBanners({
    Key? key,
    required this.section,
    this.categoryId,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<UserViewModel>(
      builder: (context, vm, _) {
        final slideAds =
            categoryId != null
                ? vm.advertisementsSlideForCategory(
                  categoryId: categoryId!,
                  sectionSlug: section,
                )
                : vm.advertisementsSlideForSection(section);

        final stripAds =
            categoryId != null
                ? vm.advertisementsStripForCategory(
                  categoryId: categoryId!,
                  sectionSlug: section,
                )
                : vm.advertisementsStripForSection(section);

        if (slideAds.isEmpty && stripAds.isEmpty) {
          return const SizedBox.shrink();
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (slideAds.isNotEmpty)
              AdvertisementSlideCarousel(advertisements: slideAds),
            ...stripAds.map((Advertisement a) {
              return Padding(
                padding: EdgeInsets.only(bottom: 12.h),
                child: AdvertisementToBanner(advertisement: a),
              );
            }),
          ],
        );
      },
    );
  }
}
