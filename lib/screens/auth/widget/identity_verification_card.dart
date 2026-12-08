import 'package:deepinheart/Controller/Viewmodel/identity_verification_provider.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Compact identity step for Korean sign-ups (admin ON).
/// Unverified: one-row CTA. Verified: slim success summary + locked chips.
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
    final verified = provider.identity != null;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: verified
            ? greenColor.withOpacity(0.06)
            : primaryColor.withOpacity(0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: verified
              ? greenColor.withOpacity(0.35)
              : primaryColor.withOpacity(0.18),
        ),
      ),
      child: verified
          ? _VerifiedStrip(identity: provider.identity!)
          : _UnverifiedStrip(
              isLoading: provider.isLoading,
              failure: provider.failure,
              serverMessage: provider.serverMessage,
              onVerify: onVerify,
            ),
    );
  }

  /// Localized user-facing text for the provider's current failure.
  static String failureMessage(IdentityVerificationProvider p) {
    return messageForFailure(p.failure, serverMessage: p.serverMessage);
  }

  static String messageForFailure(
    IdentityVerifyFailure failure, {
    String? serverMessage,
  }) {
    switch (failure) {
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
        final server = serverMessage?.trim();
        if (server != null && server.isNotEmpty) {
          return server.tr;
        }
        return "Identity verification failed. Please try again.".tr;
    }
  }
}

class _UnverifiedStrip extends StatelessWidget {
  final bool isLoading;
  final IdentityVerifyFailure failure;
  final String? serverMessage;
  final VoidCallback onVerify;

  const _UnverifiedStrip({
    required this.isLoading,
    required this.failure,
    required this.onVerify,
    this.serverMessage,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = failure != IdentityVerifyFailure.none && !isLoading;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.verified_user_outlined,
                size: 20,
                color: primaryColor,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomText(
                    text: "Identity verification".tr,
                    fontSize: FontConstants.font_13,
                    weight: FontWeightConstants.medium,
                    color: context.themed(darkGrey, Colors.white),
                  ),
                  const SizedBox(height: 2),
                  CustomText(
                    text: "identity_card_hint".tr,
                    fontSize: FontConstants.font_11,
                    color: context.textSecondaryColor(lightGREY),
                    height: 1.25,
                    maxlines: 4,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 36,
              child: TextButton(
                onPressed: isLoading ? null : onVerify,
                style: TextButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: primaryColor.withOpacity(0.5),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  minimumSize: const Size(0, 36),
                ),
                child: isLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        "Verify".tr,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
          ],
        ),
        if (hasError) ...[
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.error_outline, size: 14, color: Colors.red),
              const SizedBox(width: 6),
              Expanded(
                child: CustomText(
                  text: IdentityVerificationCard.messageForFailure(
                    failure,
                    serverMessage: serverMessage,
                  ),
                  fontSize: FontConstants.font_11,
                  color: Colors.red,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _VerifiedStrip extends StatelessWidget {
  final VerifiedIdentity identity;

  const _VerifiedStrip({required this.identity});

  @override
  Widget build(BuildContext context) {
    final genderLabel = identity.gender == 'male'
        ? "Male".tr
        : identity.gender == 'female'
            ? "Female".tr
            : '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: greenColor.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.check_rounded, size: 20, color: greenColor),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomText(
                    text: "Identity verified".tr,
                    fontSize: FontConstants.font_13,
                    weight: FontWeightConstants.medium,
                    color: greenColor,
                  ),
                  const SizedBox(height: 2),
                  CustomText(
                    text: identity.name.isEmpty ? '—' : identity.name,
                    fontSize: FontConstants.font_12,
                    weight: FontWeightConstants.medium,
                    color: context.themed(darkGrey, Colors.white),
                    maxlines: 1,
                  ),
                ],
              ),
            ),
            Icon(
              Icons.lock_outline,
              size: 16,
              color: context.textSecondaryColor(lightGREY),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (identity.phone.isNotEmpty)
              _chip(context, Icons.phone_outlined, identity.phone),
            if (identity.birthDate.isNotEmpty)
              _chip(context, Icons.cake_outlined, identity.birthDate),
            if (genderLabel.isNotEmpty)
              _chip(context, Icons.person_outline, genderLabel),
          ],
        ),
      ],
    );
  }

  Widget _chip(BuildContext context, IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: context.themed(
          Colors.white.withOpacity(0.85),
          darkSurfaceAltColor,
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.borderThemeColor()),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: context.textSecondaryColor(lightGREY)),
          const SizedBox(width: 4),
          CustomText(
            text: label,
            fontSize: FontConstants.font_11,
            color: context.themed(darkGrey, Colors.white),
          ),
        ],
      ),
    );
  }
}
