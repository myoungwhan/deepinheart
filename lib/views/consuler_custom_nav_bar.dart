import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/screens_consoler/account/account_screen.dart';
import 'package:deepinheart/screens_consoler/chat/conversation_screen.dart';
import 'package:deepinheart/screens_consoler/dashboard_screen.dart';
import 'package:deepinheart/screens_consoler/revenues/revenue_sattlements_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import 'package:deepinheart/views/app_icons.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/text_styles.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ConsulerCustomBottomNav extends StatefulWidget {
  final int? currentState;
  final Color? color;

  const ConsulerCustomBottomNav(this.currentState, {super.key, this.color});

  @override
  _ConsulerCustomBottomNavState createState() =>
      _ConsulerCustomBottomNavState();
}

class _ConsulerCustomBottomNavState extends State<ConsulerCustomBottomNav> {
  bool isSpecialUser = false;
  late int _currentIndex;
  var pref;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.currentState ?? 0;
    getPref();
  }

  Future<void> getPref() async {
    pref = await SharedPreferences.getInstance();
    isSpecialUser = pref.getBool('special_user') ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 20,
              spreadRadius: 1,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          child: BottomNavigationBar(
            currentIndex: _currentIndex,
            onTap: (index) {
              setState(() {
                _currentIndex = index;
              });
              switch (index) {
                case 0:
                  Get.off(
                    DashboardScreen(),
                    transition: Transition.noTransition,
                  );
                  break;
                case 1:
                  Get.off(
                    ConversationScreen(),
                    transition: Transition.noTransition,
                  );
                  break;
                case 2:
                  Get.off(
                    RevenueSattlementsScreen(),
                    transition: Transition.noTransition,
                  );
                  break;
                case 3:
                  Get.off(
                    AccountScreen(),
                    transition: Transition.noTransition,
                  );
                  break;
              }
            },
            type: BottomNavigationBarType.fixed,
            selectedItemColor: primaryColorConsulor,
            unselectedItemColor: Colors.grey[600],
            showUnselectedLabels: true,
            elevation: 0,
            backgroundColor: Colors.white,
            unselectedLabelStyle: textStyleRobotoRegular(fontSize: 12),
            selectedLabelStyle: textStyleRobotoRegular(
              fontSize: 12,
              weight: FontWeightConstants.medium,
              color: primaryColorConsulor,
            ),
            items: [
              BottomNavigationBarItem(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color:
                        _currentIndex == 0
                            ? primaryColorConsulor.withOpacity(0.2)
                            : Colors.transparent,
                  ),
                  child: Image.asset(
                    'images/nav/home.png',
                    width: 24.w,
                    color:
                        _currentIndex == 0
                            ? primaryColorConsulor
                            : Color(0xff6B7280),
                  ),
                ),
                label: 'Home'.tr,
              ),
              BottomNavigationBarItem(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color:
                        _currentIndex == 1
                            ? primaryColorConsulor.withOpacity(0.2)
                            : Colors.transparent,
                  ),
                  child: Consumer<UserViewModel>(
                    builder: (context, provider, child) {
                      return SvgPicture.asset(
                        AppIcons.chatsvg,
                        width: 26.w,
                        color:
                            _currentIndex == 1
                                ? primaryColorConsulor
                                : Color(0xff6B7280),
                      );
                    },
                  ),
                ),
                label: 'Chat'.tr,
              ),
              BottomNavigationBarItem(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color:
                        _currentIndex == 2
                            ? primaryColorConsulor.withOpacity(0.2)
                            : Colors.transparent,
                  ),
                  child: Icon(FontAwesomeIcons.wallet, size: 24.w),
                ),
                label: 'Settlement'.tr,
              ),
              BottomNavigationBarItem(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color:
                        _currentIndex == 3
                            ? primaryColorConsulor.withOpacity(0.2)
                            : Colors.transparent,
                  ),
                  child: Image.asset(
                    'images/nav/my.png',
                    width: 24.w,
                    color:
                        _currentIndex == 3
                            ? primaryColorConsulor
                            : Color(0xff6B7280),
                  ),
                ),
                label: 'My Profile'.tr,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
