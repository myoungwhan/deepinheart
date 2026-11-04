import 'package:deepinheart/Controller/Model/bank_account_model.dart';
import 'package:deepinheart/Controller/Viewmodel/setting_provider.dart';
import 'package:deepinheart/screens_consoler/revenues/revenue_formatters.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/custom_textfiled.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

class RevenueWithdrawSection extends StatelessWidget {
  final TextEditingController withdrawalController;
  final int withdrawableCoins;
  final int lockedCoins;
  final double requestAmount;
  final double feeAmount;
  final double netAmount;
  final String? coinsError;
  final BankAccount? bankAccount;
  final bool isLoadingBankAccount;
  final VoidCallback onRequestWithdrawal;
  final VoidCallback onChangeBankAccount;
  final VoidCallback onAmountChanged;

  const RevenueWithdrawSection({
    super.key,
    required this.withdrawalController,
    required this.withdrawableCoins,
    required this.lockedCoins,
    required this.requestAmount,
    required this.feeAmount,
    required this.netAmount,
    required this.coinsError,
    required this.bankAccount,
    required this.isLoadingBankAccount,
    required this.onRequestWithdrawal,
    required this.onChangeBankAccount,
    required this.onAmountChanged,
  });

  @override
  Widget build(BuildContext context) {
    final settingProvider = Provider.of<SettingProvider>(context);
    final withdrawableKrw =
        settingProvider.calculateCoinValue(withdrawableCoins);
    final canSubmitWithdrawal =
        withdrawableCoins > 0 &&
        coinsError == null &&
        withdrawalController.text.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(17.w),
      decoration: ShapeDecoration(
        color: context.surfaceColor,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: context.borderThemeColor(const Color(0xFFE4E7EB)),
          ),
          borderRadius: BorderRadius.circular(16.r),
        ),
        shadows: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CustomText(
            text: 'Withdraw Coins'.tr,
            fontSize: FontConstants.font_18,
            weight: FontWeightConstants.semiBold,
            color: context.themed(const Color(0xFF111726), Colors.white),
          ),
          SizedBox(height: 16.h),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: context.themed(
                const Color(0xFFEFF6FF),
                darkSurfaceAltColor,
              ),
              borderRadius: BorderRadius.circular(16.r),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    CustomText(
                      text: 'Withdrawable Coins'.tr,
                      fontSize: FontConstants.font_14,
                      weight: FontWeightConstants.medium,
                      color: context.themed(
                        const Color(0xFF374050),
                        Colors.white,
                      ),
                    ),
                    CustomText(
                      text: RevenueFormatters.formatCoins(withdrawableCoins),
                      fontSize: FontConstants.font_24,
                      weight: FontWeightConstants.bold,
                      color: primaryColorConsulor,
                    ),
                  ],
                ),
                SizedBox(height: 4.h),
                CustomText(
                  text:
                      '≈ ${RevenueFormatters.formatKrw(withdrawableKrw)} ${'(before fees)'.tr}',
                  fontSize: FontConstants.font_14,
                  color: context.textSecondaryColor(const Color(0xFF4A5462)),
                ),
                if (lockedCoins > 0) ...[
                  UIHelper.verticalSpaceSm,
                  CustomText(
                    text:
                        '${'Locked until consultation is confirmed:'.tr} ${RevenueFormatters.formatCoins(lockedCoins)} ${'coins'.tr}',
                    fontSize: FontConstants.font_12,
                    color: const Color(0xFF9CA3AF),
                    maxlines: 2,
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: 16.h),
          Customtextfield(
            required: true,
            hint: 'Enter amount'.tr,
            text: 'Withdrawal Amount'.tr,
            controller: withdrawalController,
            keyboard: TextInputType.number,
            fontSize: FontConstants.font_14,
            suffix: Padding(
              padding: const EdgeInsets.all(15.0),
              child: CustomText(
                text: 'Coins'.tr,
                color: context.textSecondaryColor(const Color(0xff6B7280)),
              ),
            ),
            onChanged: (_) => onAmountChanged(),
          ),
          if (coinsError != null)
            Padding(
              padding: EdgeInsets.only(top: 4.h, left: 4.w),
              child: CustomText(
                text: coinsError!,
                fontSize: FontConstants.font_12,
                color: Colors.red,
              ),
            ),
          SizedBox(height: 16.h),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: context.surfaceAltColor(const Color(0xFFF9FAFB)),
              borderRadius: BorderRadius.circular(16.r),
            ),
            child: Column(
              children: [
                _AmountRow(
                  label: 'Request Amount'.tr,
                  value: RevenueFormatters.formatKrw(requestAmount),
                ),
                SizedBox(height: 8.h),
                _AmountRow(
                  label:
                      '${'Fee:'.tr.replaceAll(':', '').trim()} (${settingProvider.withdrawalFeePercent}%)',
                  value: '-${RevenueFormatters.formatKrw(feeAmount)}',
                  valueColor: const Color(0xFFDB2525),
                ),
                Divider(color: context.borderThemeColor()),
                SizedBox(height: 8.h),
                _AmountRow(
                  label: 'Net Amount'.tr,
                  value: RevenueFormatters.formatKrw(netAmount),
                  labelWeight: FontWeightConstants.medium,
                  valueWeight: FontWeightConstants.bold,
                  valueSize: FontConstants.font_18,
                  valueColor: const Color(0xFF3B81F5),
                ),
              ],
            ),
          ),
          SizedBox(height: 16.h),
          CustomText(
            text: 'Withdrawal Account'.tr,
            fontSize: FontConstants.font_14,
            weight: FontWeightConstants.medium,
            color: context.themed(const Color(0xFF374050), Colors.white),
          ),
          SizedBox(height: 8.h),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: context.surfaceAltColor(const Color(0xFFF9FAFA)),
              borderRadius: BorderRadius.circular(16.r),
            ),
            child: _buildBankAccountContent(context),
          ),
          SizedBox(height: 16.h),
          SizedBox(
            width: double.infinity,
            height: 45.h,
            child: ElevatedButton(
              onPressed: canSubmitWithdrawal ? onRequestWithdrawal : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3B81F5),
                disabledBackgroundColor: const Color(0xFF93C5FD),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.r),
                ),
              ),
              child: CustomText(
                text: 'Request Withdrawal'.tr,
                fontSize: FontConstants.font_14,
                weight: FontWeightConstants.medium,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBankAccountContent(BuildContext context) {
    if (isLoadingBankAccount) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(12.h),
          child: SizedBox(
            width: 20.w,
            height: 20.h,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(primaryColorConsulor),
            ),
          ),
        ),
      );
    }

    if (bankAccount != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CustomText(
            text: bankAccount!.displayText,
            fontSize: FontConstants.font_14,
            color: context.themed(const Color(0xFF111726), Colors.white),
          ),
          CustomText(
            text: bankAccount!.holderName,
            fontSize: FontConstants.font_14,
            color: context.textSecondaryColor(const Color(0xFF4A5462)),
          ),
          SizedBox(height: 4.h),
          GestureDetector(
            onTap: onChangeBankAccount,
            child: CustomText(
              text: 'Change Account'.tr,
              fontSize: FontConstants.font_14,
              color: const Color(0xFF3B81F5),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomText(
          text: 'No bank account added'.tr,
          fontSize: FontConstants.font_14,
          color: context.textSecondaryColor(const Color(0xFF6B7280)),
        ),
        SizedBox(height: 4.h),
        GestureDetector(
          onTap: onChangeBankAccount,
          child: CustomText(
            text: 'Add Account'.tr,
            fontSize: FontConstants.font_14,
            weight: FontWeightConstants.medium,
            color: const Color(0xFF3B81F5),
          ),
        ),
      ],
    );
  }
}

class _AmountRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final FontWeight? labelWeight;
  final FontWeight? valueWeight;
  final double? valueSize;

  const _AmountRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.labelWeight,
    this.valueWeight,
    this.valueSize,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        CustomText(
          text: label,
          fontSize: FontConstants.font_14,
          weight: labelWeight ?? FontWeightConstants.regular,
          color: context.textSecondaryColor(const Color(0xFF4A5462)),
        ),
        CustomText(
          text: value,
          fontSize: valueSize ?? FontConstants.font_14,
          weight: valueWeight ?? FontWeightConstants.medium,
          color: valueColor ?? context.textPrimaryColor,
        ),
      ],
    );
  }
}
