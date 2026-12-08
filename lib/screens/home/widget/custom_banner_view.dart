import 'package:deepinheart/Controller/Model/custom_banner_model.dart';
import 'package:deepinheart/views/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_button.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/multiple_uses_badge.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:url_launcher/url_launcher.dart';

class CustomBannerView extends StatelessWidget {
  final BannerModel bannerModel;

  /// Fixed-height carousel slide: fills parent [SizedBox], text ellipsizes.
  final bool forCarousel;

  CustomBannerView({
    required this.bannerModel,
    this.forCarousel = false,
  });

  static const double sideVisualSize = 80;
  static const double actionButtonHeight = 40;
  static const double actionButtonWidth = 150;

  Future<void> _launchURL() async {
    final Uri url = Uri.parse(bannerModel.externalLink);
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    } else {
      throw 'Could not launch ${bannerModel.externalLink}';
    }
  }

  bool _hasLoadableImageUrl(String url) {
    if (url.trim().isEmpty) return false;
    final uri = Uri.tryParse(url);
    return uri != null && uri.hasScheme && uri.host.isNotEmpty;
  }

  Widget _bannerSideVisual() {
    if (_hasLoadableImageUrl(bannerModel.imageUrl)) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          bannerModel.imageUrl,
          width: sideVisualSize,
          height: sideVisualSize,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _coinFallback(),
        ),
      );
    }
    if (bannerModel.isShowCoinIcon) {
      return _coinFallback();
    }
    return const SizedBox.shrink();
  }

  Widget _coinFallback() {
    return SvgPicture.asset(
      AppIcons.coinsvg,
      width: sideVisualSize,
      height: sideVisualSize,
      colorFilter: ColorFilter.mode(orangeColor, BlendMode.srcIn),
    );
  }

  Widget _buildTappableBodyRegion(Widget child) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: bannerModel.bodyTapAction,
        borderRadius: BorderRadius.circular(8),
        child: child,
      ),
    );
  }

  Widget _buildDefaultActionButton() {
    return SizedBox(
      width: actionButtonWidth,
      height: actionButtonHeight,
      child: CustomButton(
        () =>
            bannerModel.buttonClickAction != null
                ? bannerModel.buttonClickAction!()
                : _launchURL(),
        text: bannerModel.buttonText,
        color: whiteColor,
        textcolor: primaryColor,
        fsize: FontConstants.font_16,
        weight: FontWeightConstants.medium,
      ),
    );
  }

  Widget _buildActionButton() {
    return bannerModel.customActionButton ?? _buildDefaultActionButton();
  }

  Decoration get _bannerDecoration => ShapeDecoration(
    gradient: const LinearGradient(
      begin: Alignment(0.00, 0.00),
      end: Alignment(1.00, 0.00),
      colors: [Color(0xFF246595), Color(0xFF60A5FA)],
    ),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(9.33),
    ),
    shadows: const [
      BoxShadow(
        color: Color(0x0C000000),
        blurRadius: 2.33,
        offset: Offset(0, 1.17),
        spreadRadius: 0,
      ),
    ],
  );

  Widget _buildTitleText({required int? maxLines}) {
    return CustomText(
      text: bannerModel.bannerName,
      fontSize: FontConstants.font_18,
      weight: FontWeightConstants.medium,
      color: Colors.white,
      maxlines: maxLines,
    );
  }

  Widget _buildDescriptionText({required int maxLines}) {
    return CustomText(
      text: bannerModel.couponDescription,
      fontSize: FontConstants.font_15,
      weight: FontWeightConstants.regular,
      color: Colors.white.withAlpha(200),
      maxlines: maxLines,
    );
  }

  Widget? _buildMultipleUsesRow() {
    if (!bannerModel.showMultipleUses) return null;
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 4),
      child: MultipleUsesBadge(
        forDarkBackground: true,
        accentColor: orangeColor,
      ),
    );
  }

  Widget _buildCarouselLayout() {
    final bodyTap = bannerModel.bodyTapAction;
    final multipleUsesBadge = _buildMultipleUsesRow();

    Widget description = _buildDescriptionText(maxLines: 4);

    if (bodyTap != null) {
      description = _buildTappableBodyRegion(
        Align(
          alignment: Alignment.topLeft,
          child: description,
        ),
      );
    }

    return Container(
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: _bannerDecoration,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                bodyTap != null
                    ? _buildTappableBodyRegion(_buildTitleText(maxLines: 2))
                    : _buildTitleText(maxLines: 2),
                if (multipleUsesBadge != null) multipleUsesBadge,
                UIHelper.verticalSpaceSm,
                Expanded(child: description),
                if (bannerModel.showActionButton) ...[
                  UIHelper.verticalSpaceSm,
                  _buildActionButton(),
                ],
              ],
            ),
          ),
          UIHelper.horizontalSpaceMd,
          bodyTap != null
              ? _buildTappableBodyRegion(_bannerSideVisual())
              : _bannerSideVisual(),
        ],
      ),
    );
  }

  Widget _buildStripLayout() {
    final bodyTap = bannerModel.bodyTapAction;
    final multipleUsesBadge = _buildMultipleUsesRow();
    final bodyText = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTitleText(maxLines: null),
        if (multipleUsesBadge != null) multipleUsesBadge,
        UIHelper.verticalSpaceMd,
        _buildDescriptionText(maxLines: 4),
      ],
    );

    return Container(
      width: Get.width,
      padding: const EdgeInsets.all(15),
      decoration: _bannerDecoration,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                bodyTap != null
                    ? _buildTappableBodyRegion(bodyText)
                    : bodyText,
                if (bannerModel.showActionButton) ...[
                  UIHelper.verticalSpaceMd,
                  _buildActionButton(),
                  UIHelper.verticalSpaceSm,
                ],
              ],
            ),
          ),
          UIHelper.horizontalSpaceMd,
          bodyTap != null
              ? _buildTappableBodyRegion(_bannerSideVisual())
              : _bannerSideVisual(),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (forCarousel) {
      return _buildCarouselLayout();
    }
    return _buildStripLayout();
  }
}
