import 'package:flutter/material.dart';

/// Figma-aligned design tokens for counselor booking / reservation screens.
abstract final class CounselorBookingDesignTokens {
  static const Color pageBackground = Color(0xFFF9FAFB);
  static const Color primaryBlue = Color(0xFF4285F4);
  static const Color pendingOrange = Color(0xFFF97316);
  static const Color labelGrey = Color(0xFF4B5563);
  static const Color titleDark = Color(0xFF111827);
  static const Color sectionTitleDark = Color(0xFF1F2937);
  static const Color cardBorder = Color(0xFFF3F4F6);
  static const Color dividerGrey = Color(0xFFE5E7EB);
  static const Color inputBorder = Color(0xFFD1D5DB);
  static const Color contentBoxBackground = Color(0xFFE3F2FD);
  static const Color contentBodyGrey = Color(0xFF374151);
  static const Color rejectRed = Color(0xFFEF4444);
  static const Color rejectIconBackground = Color(0xFFFEE2E2);
  static const Color confirmedBadgeGreen = Color(0xFF22C55E);
  static const Color confirmedStatusGreen = Color(0xFF16A34A);
  static const Color confirmedButtonGreen = Color(0xFF15803D);
  static const Color confirmedButtonBackground = Color(0xFFDCFCE7);
  static const Color confirmedButtonBorder = Color(0xFFBBF7D0);
  static const Color countdownBackground = Color(0xFFF3F4F6);
  static const Color placeholderGrey = Color(0xFF9CA3AF);
  static const Color pendingBannerBackground = Color(0xFFFFEDD5);
  static const Color pendingBannerBorder = Color(0xFFFED7AA);
  static const Color pendingBannerText = Color(0xFFEA580C);
  static const Color scheduledBadgeBackground = Color(0x33FFFFFF);

  static const Color gradientStart = Color(0xFF4A90E2);
  static const Color gradientEnd = Color(0xFF7BB3F0);

  static const LinearGradient confirmedHeaderGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [gradientStart, gradientEnd],
  );

  static const double radiusCard = 16;
  static const double radiusButton = 8;
  static const double radiusPill = 9999;

  static const double pendingHorizontalPadding = 16;
  static const double confirmedHorizontalPadding = 24;
}
