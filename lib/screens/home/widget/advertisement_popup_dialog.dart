import 'package:deepinheart/Controller/Model/coupon_banner_model.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/screens/home/widget/advertisement_promo_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

/// Modal popup for `banner_type: popup` advertisements (image + CTA).
class AdvertisementPopupDialog extends StatelessWidget {
  final Advertisement advertisement;

  const AdvertisementPopupDialog({Key? key, required this.advertisement})
    : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 380.h,
        width: double.infinity,
        child: AdvertisementPromoCard(
          advertisement: advertisement,
          showCloseButton: true,
          trackViewOnInit: true,
        ),
      ),
    );
  }
}

/// Shows each popup ad once per app session per section.
class AdvertisementPopupHelper {
  AdvertisementPopupHelper._();

  static final Set<String> _shownKeys = {};

  /// Allows showing Home/section popups again (used by pull-to-refresh).
  static void resetShownForSection(String section) {
    final s = section.trim();
    if (s.isEmpty) return;
    _shownKeys.removeWhere((k) => k.startsWith('${s}_'));
  }

  static Future<void> maybeShowForSection(
    BuildContext context,
    String section, {
    int? categoryId,
  }) async {
    if (!context.mounted) return;
    final vm = context.read<UserViewModel>();
    final popups =
        categoryId != null
            ? vm.advertisementsPopupForCategory(
              categoryId: categoryId,
              sectionSlug: section,
            )
            : vm.advertisementsPopupForSection(section);
    for (final ad in popups) {
      final key =
          categoryId != null
              ? 'cat_${categoryId}_${ad.id}'
              : '${section}_${ad.id}';
      if (_shownKeys.contains(key)) continue;
      _shownKeys.add(key);
      if (!context.mounted) return;
      try {
        await showDialog<void>(
          context: context,
          barrierDismissible: true,
          builder: (ctx) => AdvertisementPopupDialog(advertisement: ad),
        );
      } finally {
        // Detail/category popups should be allowed to show again
        // when the user revisits the screen.
        if (categoryId != null) {
          _shownKeys.remove(key);
        }
      }
    }
  }
}
