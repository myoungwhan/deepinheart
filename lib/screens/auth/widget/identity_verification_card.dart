import 'package:deepinheart/Controller/Viewmodel/identity_verification_provider.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_button.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Registration step shown for Korean sign-ups when admin turns on identity
/// verification. Shows a verify button, or the locked verified details.
class IdentityVerificationCard extends StatelessWidget {
  final IdentityVerificationProvider provider;
  final VoidCallback onVerify;

  const IdentityVerificationCard({
    super.key,
    required this.provider,
    required this.onVerify,
  });

  @override
  Widget build(BuildContext context) {
    final identity = provider.identity;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey.withOpacity(0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: identity != null ? Colors.green : Colors.grey.shade300,
        ),
      ),
      child:
          identity == null
              ? _buildPrompt()
              : _VerifiedDetails(identity: identity),
    );
  }

  Widget _buildPrompt() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomText(
          text: "Identity verification".tr,
          fontSize: FontConstants.font_14,
          weight: FontWeightConstants.medium,
        ),
        UIHelper.verticalSpaceSm,
        CustomText(
          text:
              "Identity verification is required to sign up in Korea. Your name, phone number, birth date and gender are filled in automatically."
                  .tr,
          fontSize: FontConstants.font_12,
          color: const Color(0xFF6A7280),
          height: 1.4,
        ),
        UIHelper.verticalSpaceMd,
        SizedBox(
          height: 50,
          child: CustomButton(
            provider.isLoading ? () {} : onVerify,
            text: provider.isLoading ? "..." : "Verify identity".tr,
            fsize: FontConstants.font_12,
          ),
        ),
        if (provider.failure != IdentityVerifyFailure.none &&
            !provider.isLoading) ...[
          UIHelper.verticalSpaceSm,
          CustomText(
            text: failureMessage(provider),
            fontSize: FontConstants.font_12,
            color: Colors.red,
          ),
        ],
      ],
    );
  }

  /// Localized user-facing text for the provider's current failure.
  static String failureMessage(IdentityVerificationProvider p) {
    switch (p.failure) {
      case IdentityVerifyFailure.underage:
        return "Members under 19 years old cannot register.".tr;
      case IdentityVerifyFailure.duplicate:
        return "This identity is already registered.".tr;
      case IdentityVerifyFailure.cancelled:
        return "Identity verification was cancelled.".tr;
      case IdentityVerifyFailure.notConfigured:
        return "Identity verification is not available right now. Please try again later."
            .tr;
      case IdentityVerifyFailure.noInternet:
        return "Network error during identity verification. Please check your connection."
            .tr;
      case IdentityVerifyFailure.failed:
      case IdentityVerifyFailure.none:
        return "Identity verification failed. Please try again.".tr;
    }
  }
}

class _VerifiedDetails extends StatelessWidget {
  final VerifiedIdentity identity;

  const _VerifiedDetails({required this.identity});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.verified, color: Colors.green, size: 20),
            const SizedBox(width: 8),
            CustomText(
              text: "Identity verified".tr,
              fontSize: FontConstants.font_14,
              weight: FontWeightConstants.medium,
              color: Colors.green,
            ),
          ],
        ),
        UIHelper.verticalSpaceSm,
        _row("Name".tr, identity.name),
        _row("Phone Number".tr, identity.phone),
        _row("Birth date".tr, identity.birthDate),
        _row(
          "Gender".tr,
          identity.gender == 'male'
              ? "Male".tr
              : identity.gender == 'female'
              ? "Female".tr
              : '-',
        ),
        UIHelper.verticalSpaceSm,
        CustomText(
          text: "Verified information cannot be edited.".tr,
          fontSize: FontConstants.font_12,
          color: greyColor,
        ),
      ],
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: CustomText(
              text: label,
              fontSize: FontConstants.font_12,
              color: const Color(0xFF6A7280),
            ),
          ),
          Expanded(
            child: CustomText(
              text: value.isEmpty ? '-' : value,
              fontSize: FontConstants.font_12,
              weight: FontWeightConstants.medium,
            ),
          ),
        ],
      ),
    );
  }
}
