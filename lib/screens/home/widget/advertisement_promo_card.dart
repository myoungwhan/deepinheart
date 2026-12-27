import 'package:deepinheart/Controller/Model/coupon_banner_model.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:deepinheart/screens/home/widget/advertisement_cta_handler.dart';
import 'package:deepinheart/services/banner_text_utils.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_button.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/multiple_uses_badge.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

/// Shared promo layout: full-bleed background image with text overlay + CTA.
///
/// Used in the modal popup and in the horizontal slide carousel (`compact: true`).
class AdvertisementPromoCard extends StatefulWidget {
  final Advertisement advertisement;
  final bool compact;
  final bool showCloseButton;
  final bool trackViewOnInit;

  const AdvertisementPromoCard({
    Key? key,
    required this.advertisement,
    this.compact = false,
    this.showCloseButton = false,
    this.trackViewOnInit = false,
  }) : super(key: key);

  static bool hasLoadableImage(String url) {
    if (url.trim().isEmpty) return false;
    final uri = Uri.tryParse(url);
    return uri != null && uri.hasScheme && uri.host.isNotEmpty;
  }

  static String titleFor(Advertisement advertisement) {
    if (advertisement.bannerName.isNotEmpty) {
      return advertisement.bannerName;
    }
    return stripHtmlTags(advertisement.description);
  }

  static String highlightFor(Advertisement advertisement) {
    final highlight = advertisement.promoHighlight?.trim();
    if (highlight == null || highlight.isEmpty) return '';
    return highlight;
  }

  static String descriptionFor(Advertisement advertisement) {
    final desc = stripHtmlTags(advertisement.description);
    if (desc.isEmpty) return '';
    if (advertisement.bannerName.isNotEmpty) return desc;
    return '';
  }

  static String footerFor(Advertisement advertisement) {
    final footer = advertisement.footerText?.trim();
    if (footer == null || footer.isEmpty) return '';
    return footer;
  }

  static String bodyFor(Advertisement advertisement) {
    final bodyParts = <String>[];
    final highlight = highlightFor(advertisement);
    if (highlight.isNotEmpty) bodyParts.add(highlight);
    final desc = descriptionFor(advertisement);
    if (desc.isNotEmpty) bodyParts.add(desc);
    final footer = footerFor(advertisement);
    if (footer.isNotEmpty) bodyParts.add(footer);
    return bodyParts.join('\n\n');
  }

  static String buttonLabelFor(Advertisement advertisement) {
    final text = advertisement.buttonText;
    if (text != null && text.trim().isNotEmpty) {
      return text.trim();
    }
    return 'Learn more'.tr;
  }

  @override
  State<AdvertisementPromoCard> createState() => _AdvertisementPromoCardState();
}

class _AdvertisementPromoCardState extends State<AdvertisementPromoCard> {
  bool _bodyPending = false;

  int get _descriptionMaxLines => widget.compact ? 2 : 4;

  double get _borderRadius => widget.compact ? 9.33 : 16;

  static const _gradientFallback = LinearGradient(
    begin: Alignment(0.00, 0.00),
    end: Alignment(1.00, 0.00),
    colors: [Color(0xFF246595), Color(0xFF60A5FA)],
  );

  static const _scrimGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0x00000000),
      Color(0x66000000),
      Color(0xB3000000),
    ],
    stops: [0.0, 0.45, 1.0],
  );

  @override
  void initState() {
    super.initState();
    if (widget.trackViewOnInit) {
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

  Widget _buildBackgroundImage(String imageUrl, bool hasImage) {
    if (!hasImage) {
      return const DecoratedBox(
        decoration: BoxDecoration(gradient: _gradientFallback),
      );
    }

    return Image.network(
      imageUrl,
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(decoration: BoxDecoration(gradient: _gradientFallback)),
            Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white.withValues(alpha: 0.9),
                value:
                    progress.expectedTotalBytes != null
                        ? progress.cumulativeBytesLoaded /
                            progress.expectedTotalBytes!
                        : null,
              ),
            ),
          ],
        );
      },
      errorBuilder: (_, __, ___) => const DecoratedBox(
        decoration: BoxDecoration(gradient: _gradientFallback),
      ),
    );
  }

  Widget _buildOverlayTextContent({
    required String title,
    required String highlight,
    required String description,
    required String footer,
  }) {
    final titleSize =
        widget.compact ? FontConstants.font_16 : FontConstants.font_18;
    final highlightSize =
        widget.compact ? FontConstants.font_18 : FontConstants.font_20;

    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title.isNotEmpty) ...[
          CustomText(
            text: title,
            fontSize: titleSize,
            weight: FontWeightConstants.bold,
            color: Colors.white,
            maxlines: widget.compact ? 2 : 3,
          ),
          SizedBox(height: widget.compact ? 4 : 6),
        ],
        if (highlight.isNotEmpty) ...[
          CustomText(
            text: highlight,
            fontSize: highlightSize,
            weight: FontWeightConstants.bold,
            color: orangeColor,
            maxlines: widget.compact ? 1 : 2,
          ),
          SizedBox(height: widget.compact ? 4 : 6),
        ],
        if (description.isNotEmpty) ...[
          CustomText(
            text: description,
            fontSize: FontConstants.font_14,
            weight: FontWeightConstants.regular,
            color: Colors.white.withValues(alpha: 0.85),
            maxlines: _descriptionMaxLines,
          ),
          SizedBox(height: widget.compact ? 4 : 6),
        ],
        if (footer.isNotEmpty) ...[
          CustomText(
            text: footer,
            fontSize: FontConstants.font_12,
            weight: FontWeightConstants.regular,
            color: Colors.white.withValues(alpha: 0.75),
            maxlines: widget.compact ? 1 : 2,
          ),
          SizedBox(height: widget.compact ? 6 : 8),
        ],
        if (allowsMultipleUses(widget.advertisement)) ...[
          MultipleUsesBadge(
            compact: widget.compact,
            forDarkBackground: true,
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<UserViewModel>();
    final imageUrl = ApiEndPoints.fixApiUrl(widget.advertisement.bannerImage);
    final hasImage = AdvertisementPromoCard.hasLoadableImage(imageUrl);
    final title = AdvertisementPromoCard.titleFor(widget.advertisement);
    final highlight = AdvertisementPromoCard.highlightFor(widget.advertisement);
    final description = AdvertisementPromoCard.descriptionFor(widget.advertisement);
    final footer = AdvertisementPromoCard.footerFor(widget.advertisement);
    final buttonLabel = AdvertisementPromoCard.buttonLabelFor(widget.advertisement);

    final card = Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(_borderRadius),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(child: _buildBackgroundImage(imageUrl, hasImage)),
          const Positioned.fill(
            child: DecoratedBox(decoration: BoxDecoration(gradient: _scrimGradient)),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: widget.compact ? 12 : 16,
            top: widget.showCloseButton ? 44 : 16,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: _bodyPending ? null : () => _onBodyTap(vm),
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: _buildOverlayTextContent(
                          title: title,
                          highlight: highlight,
                          description: description,
                          footer: footer,
                        ),
                      ),
                    ),
                  ),
                ),
                if (widget.advertisement.showCtaButton) ...[
                  SizedBox(height: widget.compact ? 8 : 10),
                  SizedBox(
                    width: double.infinity,
                    height: widget.compact ? 40 : 44,
                    child: _AdvertisementPromoCtaButton(
                      advertisement: widget.advertisement,
                      vm: vm,
                      label: buttonLabel,
                      compact: widget.compact,
                      closeOnNavigate: widget.showCloseButton,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (widget.showCloseButton)
            Positioned(
              top: 4,
              right: 4,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          if (_bodyPending)
            Positioned.fill(
              child: ColoredBox(
                color: const Color(0x33000000),
                child: Center(
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    if (widget.compact) {
      return SizedBox.expand(child: card);
    }

    return card;
  }
}

class _AdvertisementPromoCtaButton extends StatefulWidget {
  final Advertisement advertisement;
  final UserViewModel vm;
  final String label;
  final bool compact;
  final bool closeOnNavigate;

  const _AdvertisementPromoCtaButton({
    required this.advertisement,
    required this.vm,
    required this.label,
    required this.compact,
    required this.closeOnNavigate,
  });

  @override
  State<_AdvertisementPromoCtaButton> createState() =>
      _AdvertisementPromoCtaButtonState();
}

class _AdvertisementPromoCtaButtonState extends State<_AdvertisementPromoCtaButton> {
  bool _pending = false;

  Future<void> _onTap() async {
    if (_pending) return;
    setState(() => _pending = true);
    try {
      await AdvertisementCtaHandler.handlePromoButtonTap(
        context,
        widget.advertisement,
        widget.vm,
        onBeforeNavigate:
            widget.closeOnNavigate
                ? () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  }
                }
                : null,
      );
    } finally {
      if (mounted) {
        setState(() => _pending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final backgroundColor = Advertisement.ctaBackgroundColor(widget.advertisement);
    final textColor = Advertisement.ctaTextColor(widget.advertisement);

    return CustomButton(
      _pending ? null : _onTap,
      text: _pending ? '' : widget.label,
      color: backgroundColor,
      textcolor: textColor,
      fsize: widget.compact ? FontConstants.font_14 : FontConstants.font_16,
      isDisable: _pending,
      child:
          _pending
              ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: textColor,
                ),
              )
              : null,
    );
  }
}
