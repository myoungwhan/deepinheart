import 'package:deepinheart/services/locale_currency.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:flutter/material.dart';

class PriceWithCurrency extends StatelessWidget {
  final String amount;
  final bool isLineThroug;
  final double fSize;

  const PriceWithCurrency({
    Key? key,
    required this.amount,
    this.isLineThroug = false,
    this.fSize = 14.0,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final symbol = LocaleCurrency.symbol;
    final formatted =
        LocaleCurrency.isUsdLocale
            ? _formatUsd(amount)
            : UIHelper.getCurrencyFormate(amount);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomText(
          text: symbol,
          weight:
              isLineThroug
                  ? FontWeightConstants.regular
                  : FontWeightConstants.black,
          fontSize: fSize,
          decoration: isLineThroug ? TextDecoration.lineThrough : null,
        ),
        CustomText(
          text: formatted,
          weight:
              isLineThroug
                  ? FontWeightConstants.regular
                  : FontWeightConstants.black,
          fontSize: fSize,
          decoration: isLineThroug ? TextDecoration.lineThrough : null,
        ),
      ],
    );
  }

  static String _formatUsd(String amount) {
    final value = double.tryParse(amount.replaceAll(',', '')) ?? 0;
    return value.toStringAsFixed(2).replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
  }
}
