import 'package:carousel_slider/carousel_slider.dart';
import 'package:deepinheart/Controller/Model/coupon_banner_model.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/screens/home/widget/advertisement_promo_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

/// Horizontal carousel for admin `banner_type: slide` advertisements.
class AdvertisementSlideCarousel extends StatefulWidget {
  static double carouselHeight(BuildContext context) => 270.h;

  final List<Advertisement> advertisements;

  const AdvertisementSlideCarousel({
    Key? key,
    required this.advertisements,
  }) : super(key: key);

  @override
  State<AdvertisementSlideCarousel> createState() =>
      _AdvertisementSlideCarouselState();
}

class _AdvertisementSlideCarouselState extends State<AdvertisementSlideCarousel> {
  static const _autoPlayInterval = Duration(seconds: 6);

  final CarouselSliderController _carouselController = CarouselSliderController();

  int _currentIndex = 0;
  bool _autoPlayEnabled = true;

  List<Advertisement> get _ads => widget.advertisements;

  bool get _hasMultipleSlides => _ads.length > 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _trackSlideView(_currentIndex));
  }

  void _trackSlideView(int index) {
    if (!mounted || index < 0 || index >= _ads.length) return;
    context.read<UserViewModel>().trackBannerView(_ads[index].id);
  }

  Widget _buildSlideItem(Advertisement ad) {
    return AdvertisementPromoCard(
      advertisement: ad,
      compact: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_ads.isEmpty) {
      return const SizedBox.shrink();
    }

    final carouselHeight = AdvertisementSlideCarousel.carouselHeight(context);

    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: SizedBox(
        height: carouselHeight,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            CarouselSlider.builder(
              carouselController: _carouselController,
              itemCount: _ads.length,
              itemBuilder: (context, index, realIndex) {
                return Padding(
                  padding: EdgeInsets.symmetric(horizontal: 2.w),
                  child: SizedBox(
                    width: double.infinity,
                    height: carouselHeight,
                    child: _buildSlideItem(_ads[index]),
                  ),
                );
              },
              options: CarouselOptions(
                height: carouselHeight,
                viewportFraction: 1.0,
                enlargeCenterPage: false,
                enableInfiniteScroll: _hasMultipleSlides,
                autoPlay: _autoPlayEnabled && _hasMultipleSlides,
                autoPlayInterval: _autoPlayInterval,
                autoPlayAnimationDuration: const Duration(milliseconds: 800),
                onPageChanged: (index, reason) {
                  setState(() => _currentIndex = index);
                  _trackSlideView(index);
                },
              ),
            ),
            Positioned(
              right: 8.w,
              bottom: 8.h,
              child: _SlideCarouselControls(
                currentIndex: _currentIndex,
                total: _ads.length,
                autoPlayEnabled: _autoPlayEnabled,
                showPauseControl: _hasMultipleSlides,
                onToggleAutoPlay: _toggleAutoPlay,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _toggleAutoPlay() {
    if (!_hasMultipleSlides) return;

    setState(() {
      _autoPlayEnabled = !_autoPlayEnabled;
    });

    if (_autoPlayEnabled) {
      _carouselController.startAutoPlay();
    } else {
      _carouselController.stopAutoPlay();
    }
  }
}

class _SlideCarouselControls extends StatelessWidget {
  final int currentIndex;
  final int total;
  final bool autoPlayEnabled;
  final bool showPauseControl;
  final VoidCallback onToggleAutoPlay;

  const _SlideCarouselControls({
    required this.currentIndex,
    required this.total,
    required this.autoPlayEnabled,
    required this.showPauseControl,
    required this.onToggleAutoPlay,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showPauseControl) ...[
            InkWell(
              onTap: onToggleAutoPlay,
              borderRadius: BorderRadius.circular(12.r),
              child: Padding(
                padding: EdgeInsets.all(4.w),
                child: Icon(
                  autoPlayEnabled ? Icons.pause : Icons.play_arrow,
                  color: Colors.white,
                  size: 16.sp,
                ),
              ),
            ),
            SizedBox(width: 6.w),
          ],
          Text(
            '${currentIndex + 1} / $total',
            style: TextStyle(
              color: Colors.white,
              fontSize: 12.sp,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
