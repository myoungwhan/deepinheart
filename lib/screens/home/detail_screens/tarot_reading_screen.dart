import 'package:blurrycontainer/blurrycontainer.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:deepinheart/Controller/Model/counselor_model.dart';
import 'package:deepinheart/Controller/Model/faq_and_reviews_model.dart';
import 'package:deepinheart/Controller/Model/freq_question_model.dart';
import 'package:deepinheart/Controller/Model/texnomy_model.dart';
import 'package:deepinheart/Controller/Viewmodel/service_provider.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/screens/home/widget/advertisement_popup_dialog.dart';
import 'package:deepinheart/screens/home/widget/advoisor_tile.dart';
import 'package:deepinheart/screens/home/widget/custom_titlewithbutton.dart';
import 'package:deepinheart/screens/home/widget/section_promo_banners.dart';
import 'package:deepinheart/screens/home/widget/freq_question_tile.dart';
import 'package:deepinheart/screens/retings/widget/rating_tileview.dart';
import 'package:deepinheart/views/custom_appbar.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

class TarotReadingScreen extends StatefulWidget {
  final Category model;
  TarotReadingScreen({Key? key, required this.model}) : super(key: key);

  @override
  _TarotReadingScreenState createState() => _TarotReadingScreenState();
}

class _TarotReadingScreenState extends State<TarotReadingScreen> {
  bool isForune = true;
  List<CounselorData> counselors = [];
  bool isLoading = true;

  // FAQ and Reviews data
  List<FaqItem> faqs = [];
  List<ReviewItem> reviews = [];
  bool isLoadingFaqAndReviews = true;
  ServiceProvider? _serviceProvider;

  @override
  void initState() {
    super.initState();
    if (widget.model.name != enumServiceSection.Fortune.name) {
      isForune = false;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _serviceProvider = context.read<ServiceProvider>();
      _serviceProvider!.startCounselorStatusPolling();
      _loadCounselors();
      _loadFaqAndReviews();
      AdvertisementPopupHelper.maybeShowForSection(
        context,
        'fortune',
        categoryId: widget.model.id,
      );
    });
  }

  @override
  void dispose() {
    _serviceProvider?.stopCounselorStatusPolling();
    super.dispose();
  }

  Future<void> _loadCounselors() async {
    final serviceProvider = Provider.of<ServiceProvider>(
      context,
      listen: false,
    );
    setState(() {
      isLoading = true;
    });

    try {
      final result = await serviceProvider.fetchCounselorsByCategory(
        widget.model.id.toString(),
        showGlobalLoading: false,
      );
      setState(() {
        counselors = result;
        isLoading = false;
      });
    } catch (e) {
      print('Error loading counselors: $e');
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> _loadFaqAndReviews() async {
    final serviceProvider = Provider.of<ServiceProvider>(
      context,
      listen: false,
    );
    setState(() {
      isLoadingFaqAndReviews = true;
    });

    try {
      final result = await serviceProvider.fetchFaqAndReviews(widget.model.id);
      if (result != null) {
        setState(() {
          faqs = result.faqs;
          reviews = result.reviews;
          isLoadingFaqAndReviews = false;
        });
      } else {
        setState(() {
          isLoadingFaqAndReviews = false;
        });
      }
    } catch (e) {
      print('Error loading FAQ and Reviews: $e');
      setState(() {
        isLoadingFaqAndReviews = false;
      });
    }
  }


  @override
  Widget build(BuildContext context) {
    final popularTitle =
        widget.model.displayPopularTitle("Popular Tarot Readers".tr);
    final featuresTitle =
        widget.model.displayFeaturesTitle("Features of Tarot Reading".tr);

    return Scaffold(
      appBar: customAppBar(title: widget.model.name.tr, isLogo: false),
      body: SingleChildScrollView(
        padding: EdgeInsets.only(bottom: scrollBottomInset(context)),
        child: Column(
          children: [
            // tarot reading card
            tarotHeader(),
           
            Container(
              margin: EdgeInsets.all(15.r),
              width: 1.sw,
              child: Column(
                children: [
                  CustomTitleWithButton(title: popularTitle),
                  UIHelper.verticalSpaceMd,

                  // Counselors List
                  isLoading
                      ? Center(
                        child: Padding(
                          padding: EdgeInsets.all(40.h),
                          child: CircularProgressIndicator(),
                        ),
                      )
                      : counselors.isEmpty
                      ? _buildEmptyState()
                      : ListView.separated(
                        shrinkWrap: true,
                        physics: NeverScrollableScrollPhysics(),
                        itemCount: counselors.length,
                        padding: EdgeInsets.zero,
                        separatorBuilder:
                            (context, index) => Divider(color: context.borderThemeColor(Colors.grey.shade300),thickness: 0.8.r,),
                        itemBuilder: (context, index) {
                          final sectionId = context
                                  .read<UserViewModel>()
                                  .texnomyData
                                  ?.fortune
                                  .id ??
                              0;
                          return AdvoisorTile(
                            model: counselors[index],
                            sectionId: sectionId,
                          );
                        },
                      ),
                  Padding(
                    padding: EdgeInsets.only(top: 8.h),
                    child: SectionPromoBanners(
                      section: 'fortune',
                      categoryId: widget.model.id,
                    ),
                  ),
                  CustomTitleWithButton(title: featuresTitle),
                  UIHelper.verticalSpaceMd,

                  // Features GridView: from API when available, else fallback
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 12.w,
                    mainAxisSpacing: 12.h,
                    childAspectRatio: 1.25,
                    children:
                        widget.model.features.isNotEmpty
                            ? widget.model.features
                                .asMap()
                                .entries
                                .map(
                                  (e) => buildFeatureCard(
                                    icon: e.value.image ?? '',
                                    title: e.value.title,
                                    description: e.value.text,
                                    color:
                                        _tarotFeatureColors[e.key %
                                            _tarotFeatureColors.length],
                                  ),
                                )
                                .toList()
                            : [],
                  ),

                  UIHelper.verticalSpaceMd,
                  CustomTitleWithButton(title: "Reviews".tr),
                  UIHelper.verticalSpaceSm,

                  // Reviews List from API
                  isLoadingFaqAndReviews
                      ? Center(
                        child: Padding(
                          padding: EdgeInsets.all(20.h),
                          child: CircularProgressIndicator(),
                        ),
                      )
                      : reviews.isEmpty
                      ? _buildEmptyReviews()
                      : SizedBox(
                        height: 150.0.h,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: reviews.length,
                          itemBuilder: (context, index) {
                            return RatingTileview(review: reviews[index]);
                          },
                        ),
                      ),

                  UIHelper.verticalSpaceMd,
                  CustomTitleWithButton(title: "Frequently Asked Questions".tr),
                  UIHelper.verticalSpaceSm,

                  // FAQ List from API
                  isLoadingFaqAndReviews
                      ? Center(
                        child: Padding(
                          padding: EdgeInsets.all(20.h),
                          child: CircularProgressIndicator(),
                        ),
                      )
                      : faqs.isEmpty
                      ? _buildEmptyFaqs()
                      : Column(children: _buildFAQList()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyReviews() {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 20.h),
      child: Center(
        child: CustomText(
          text: "No reviews available yet".tr,
          fontSize: FontConstants.font_14,
          color: context.textSecondaryColor(Colors.grey.shade500),
        ),
      ),
    );
  }

  Widget _buildEmptyFaqs() {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 20.h),
      child: Center(
        child: CustomText(
          text: "No FAQs available yet".tr,
          fontSize: FontConstants.font_14,
          color: context.textSecondaryColor(Colors.grey.shade500),
        ),
      ),
    );
  }

  Container tarotHeader() {
    return Container(
      width: 1.sw,
      height: 0.45.sh,
      decoration: BoxDecoration(
        image: DecorationImage(
          fit: BoxFit.cover,
          image: CachedNetworkImageProvider(
            widget.model.background_image.isNotEmpty
                ? widget.model.background_image
                : widget.model.image,
          ),
        ),
      ),
      child: BlurryContainer(
        blur: 0,
        elevation: 1,

        padding: EdgeInsets.all(15.r),
        color: Colors.black.withOpacity(0.7),
        borderRadius: BorderRadius.circular(0),

        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CustomText(
              text: widget.model.displayHeroTitle("Tarot Reading".tr),
              fontSize: FontConstants.font_24,
              weight: FontWeightConstants.bold,
              color: Colors.white,
            ),
            UIHelper.verticalSpaceMd,
            CustomText(
              text: widget.model.description,
              fontSize: FontConstants.font_14,
              color: Colors.white,
              height: 2.h,
            ),
            UIHelper.verticalSpaceMd,
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 40.h),
      child: Column(
        children: [
          Icon(Icons.people_outline, size: 48.w, color: Colors.grey.shade400),
          SizedBox(height: 16.h),
          CustomText(
            text: "No Counselors Available".tr,
            fontSize: FontConstants.font_16,
            weight: FontWeightConstants.semiBold,
            color: context.textSecondaryColor(Colors.grey.shade600),
          ),
          SizedBox(height: 8.h),
          CustomText(
            text: "Please check back later".tr,
            fontSize: FontConstants.font_14,
            color: context.textSecondaryColor(Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  // Build FAQ List from API data
  List<Widget> _buildFAQList() {
    return faqs
        .map(
          (faq) => Padding(
            padding: EdgeInsets.only(bottom: 8.h),
            child: FreqQuestionTile(
              skipTranslation: true,
              model: FreqQuestionModel(
                qestion: faq.title,
                ans: faq.plainDetail,
              ),
            ),
          ),
        )
        .toList();
  }

  // Feature Card Widget
}

const _tarotFeatureColors = [
  Color(0xff3B82F6),
  Color(0xff8B5CF6),
  Color(0xff06B6D4),
  Color(0xff8B5CF6),
];

Widget buildFeatureCard({
  required String icon,
  required String title,
  required String description,
  required Color color,
}) {
  return Container(
    padding: EdgeInsets.symmetric(horizontal: 12.r),
    decoration: BoxDecoration(
      color: appIsDark ? darkSurfaceColor : Colors.white,
      borderRadius: BorderRadius.circular(12.r),
      border: Border.all(
        color: appIsDark ? darkBorderColor : Colors.grey.shade200,
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.04),
          blurRadius: 8,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Icon
        // Container(
        //   padding: EdgeInsets.all(10.w),
        //   decoration: BoxDecoration(
        //     color: color.withOpacity(0.3),
        //     borderRadius: BorderRadius.circular(30.r),
        //   ),
        //   child: Icon(icon, color: color, size: 24.w),
        // ),
        CachedNetworkImage(
          imageUrl: icon,
          width: 45.w,
          height: 45.w,
          fit: BoxFit.cover,
        ),
        UIHelper.verticalSpaceSm,

        // Title
        CustomText(
          text: title,
          fontSize: FontConstants.font_14,
          weight: FontWeightConstants.medium,
          maxlines: 2,
        ),

        // Description
        UIHelper.verticalSpaceSm5,
        CustomText(
          text: description,
          fontSize: FontConstants.font_12,
          weight: FontWeightConstants.regular,
          color: appIsDark ? darkTextSecondaryColor : lightGREY,

          // maxlines: 2,
        ),
      ],
    ),
  );
}

  /// Extra scroll padding below FAQs so content clears the system nav/gesture bar.
  double scrollBottomInset(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return safeBottom + 32.h;
  }
