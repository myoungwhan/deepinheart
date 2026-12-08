import 'package:deepinheart/Controller/Model/coupon_banner_model.dart';
import 'package:deepinheart/Controller/Model/custom_banner_model.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/screens/home/widget/advertisement_cta_handler.dart';
import 'package:deepinheart/screens/home/widget/custom_banner_view.dart';
import 'package:deepinheart/services/banner_text_utils.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_button.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:get/get.dart';

/// Maps API [Advertisement] + loaded [CouponBanner]s into [CustomBannerView] with CTA routing.
class AdvertisementToBanner extends StatefulWidget {
  final Advertisement advertisement;
  final bool forCarousel;

  const AdvertisementToBanner({
    Key? key,
    required this.advertisement,
    this.forCarousel = false,
  }) : super(key: key);

  @override
  State<AdvertisementToBanner> createState() => _AdvertisementToBannerState();
}

class _AdvertisementToBannerState extends State<AdvertisementToBanner> {
  bool _bodyPending = false;

  @override
  void initState() {
    super.initState();
    if (!widget.forCarousel) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<UserViewModel>().trackBannerView(widget.advertisement.id);
      });
    }
  }

  Future<void> _onBodyTap(UserViewModel vm) async {
    if (_bodyPending) return;
    setState(() => _bodyPending = true);
    try {
      await AdvertisementCtaHandler.handlePromoBodyTap(
        context,
        widget.advertisement,
        vm,
      );
    } finally {
      if (mounted) {
        setState(() => _bodyPending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<UserViewModel>();
    final advertisement = widget.advertisement;

    final title =
        advertisement.bannerName.isNotEmpty
            ? advertisement.bannerName
            : stripHtmlTags(advertisement.description).isNotEmpty
            ? stripHtmlTags(advertisement.description).split(' ').take(6).join(' ')
            : '';

    final bodyParts = <String>[];
    if (advertisement.promoHighlight != null &&
        advertisement.promoHighlight!.trim().isNotEmpty) {
      bodyParts.add(advertisement.promoHighlight!.trim());
    }
    final desc = stripHtmlTags(advertisement.description);
    if (desc.isNotEmpty) bodyParts.add(desc);
    if (advertisement.footerText != null &&
        advertisement.footerText!.trim().isNotEmpty) {
      bodyParts.add(advertisement.footerText!.trim());
    }
    final body = bodyParts.join('\n\n');

    final buttonLabel =
        (advertisement.buttonText != null &&
                advertisement.buttonText!.trim().isNotEmpty)
            ? advertisement.buttonText!.trim()
            : 'Learn more'.tr;

    final showCta = advertisement.showCtaButton;
    final model = BannerModel(
      bannerName: title.isNotEmpty ? title : 'Promotion'.tr,
      bannerType: advertisement.bannerType,
      imageUrl: advertisement.bannerImage,
      externalLink: advertisement.externalLink ?? '',
      couponDescription: body.isNotEmpty ? body : ' '.tr,
      buttonText: buttonLabel,
      buttonClickAction: null,
      bodyTapAction: _bodyPending ? null : () => _onBodyTap(vm),
      isShowCoinIcon: advertisement.bannerImage.isEmpty,
      customActionButton:
          showCta
              ? _AdvertisementStripCtaButton(
                advertisement: advertisement,
                vm: vm,
                label: buttonLabel,
              )
              : null,
      showMultipleUses: advertisement.allowMultipleDiscountUsesPerUser,
      showActionButton: showCta,
    );

    return Stack(
      fit: widget.forCarousel ? StackFit.expand : StackFit.loose,
      children: [
        CustomBannerView(bannerModel: model, forCarousel: widget.forCarousel),
        if (_bodyPending)
          Positioned.fill(
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9.33),
                ),
                alignment: Alignment.center,
                child: const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _AdvertisementStripCtaButton extends StatefulWidget {
  final Advertisement advertisement;
  final UserViewModel vm;
  final String label;

  const _AdvertisementStripCtaButton({
    required this.advertisement,
    required this.vm,
    required this.label,
  });

  @override
  State<_AdvertisementStripCtaButton> createState() =>
      _AdvertisementStripCtaButtonState();
}

class _AdvertisementStripCtaButtonState extends State<_AdvertisementStripCtaButton> {
  bool _pending = false;

  Future<void> _onTap() async {
    if (_pending) return;
    setState(() => _pending = true);
    try {
      await AdvertisementCtaHandler.handlePromoButtonTap(
        context,
        widget.advertisement,
        widget.vm,
      );
    } finally {
      if (mounted) {
        setState(() => _pending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: CustomBannerView.actionButtonWidth,
      height: CustomBannerView.actionButtonHeight,
      child: CustomButton(
        _pending ? null : _onTap,
        text: _pending ? '' : widget.label,
        color: whiteColor,
        textcolor: primaryColor,
        fsize: FontConstants.font_16,
        isDisable: _pending,
        child:
            _pending
                ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: primaryColor,
                  ),
                )
                : null,
      ),
    );
  }
}
