import 'package:deepinheart/Controller/Model/revenue_statements_model.dart';
import 'package:deepinheart/screens_consoler/revenues/revenue_formatters.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

class RevenueHistorySection extends StatelessWidget {
  final int selectedTab;
  final ValueChanged<int> onTabChanged;
  final DateTime? consultationFromDate;
  final DateTime? consultationToDate;
  final DateTime? withdrawalFromDate;
  final DateTime? withdrawalToDate;
  final ValueChanged<DateTime?> onConsultationFromDateChanged;
  final ValueChanged<DateTime?> onConsultationToDateChanged;
  final ValueChanged<DateTime?> onWithdrawalFromDateChanged;
  final ValueChanged<DateTime?> onWithdrawalToDateChanged;
  final String consultationStatusFilter;
  final String withdrawalStatusFilter;
  final ValueChanged<String> onConsultationStatusChanged;
  final ValueChanged<String> onWithdrawalStatusChanged;
  final String periodTotalLabel;
  final String periodTotalValue;
  final String periodCountLabel;
  final String periodCountValue;
  final List<ConsultationHistoryItem> consultations;
  final List<WithdrawHistoryItem> withdrawals;
  final int consultationCurrentPage;
  final int withdrawalCurrentPage;
  final int itemsPerPage;
  final ValueChanged<int> onConsultationPageChanged;
  final ValueChanged<int> onWithdrawalPageChanged;

  const RevenueHistorySection({
    super.key,
    required this.selectedTab,
    required this.onTabChanged,
    required this.consultationFromDate,
    required this.consultationToDate,
    required this.withdrawalFromDate,
    required this.withdrawalToDate,
    required this.onConsultationFromDateChanged,
    required this.onConsultationToDateChanged,
    required this.onWithdrawalFromDateChanged,
    required this.onWithdrawalToDateChanged,
    required this.consultationStatusFilter,
    required this.withdrawalStatusFilter,
    required this.onConsultationStatusChanged,
    required this.onWithdrawalStatusChanged,
    required this.periodTotalLabel,
    required this.periodTotalValue,
    required this.periodCountLabel,
    required this.periodCountValue,
    required this.consultations,
    required this.withdrawals,
    required this.consultationCurrentPage,
    required this.withdrawalCurrentPage,
    required this.itemsPerPage,
    required this.onConsultationPageChanged,
    required this.onWithdrawalPageChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: context.borderThemeColor(const Color(0xFFE5E7EB)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 1,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        children: [
          _UnderlineTabs(
            selectedTab: selectedTab,
            onTabChanged: onTabChanged,
          ),
          Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              children: [
                _PeriodSummary(
                  totalLabel: periodTotalLabel,
                  totalValue: periodTotalValue,
                  countLabel: periodCountLabel,
                  countValue: periodCountValue,
                ),
                UIHelper.verticalSpaceMd,
                Row(
                  children: [
                    Expanded(
                      child: _DatePickerField(
                        date:
                            selectedTab == 0
                                ? consultationFromDate
                                : withdrawalFromDate,
                        onDateSelected:
                            selectedTab == 0
                                ? onConsultationFromDateChanged
                                : onWithdrawalFromDateChanged,
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8.w),
                      child: CustomText(
                        text: '~',
                        fontSize: FontConstants.font_16,
                        weight: FontWeightConstants.medium,
                      ),
                    ),
                    Expanded(
                      child: _DatePickerField(
                        date:
                            selectedTab == 0
                                ? consultationToDate
                                : withdrawalToDate,
                        onDateSelected:
                            selectedTab == 0
                                ? onConsultationToDateChanged
                                : onWithdrawalToDateChanged,
                      ),
                    ),
                  ],
                ),
                UIHelper.verticalSpaceMd,
                if (selectedTab == 0)
                  _ConsultationFilters(
                    selected: consultationStatusFilter,
                    onChanged: onConsultationStatusChanged,
                  )
                else
                  _WithdrawalFilters(
                    selected: withdrawalStatusFilter,
                    onChanged: onWithdrawalStatusChanged,
                  ),
                UIHelper.verticalSpaceMd,
                if (selectedTab == 0)
                  _ConsultationList(
                    items: consultations,
                    currentPage: consultationCurrentPage,
                    itemsPerPage: itemsPerPage,
                    onPageChanged: onConsultationPageChanged,
                  )
                else
                  _WithdrawalList(
                    items: withdrawals,
                    currentPage: withdrawalCurrentPage,
                    itemsPerPage: itemsPerPage,
                    onPageChanged: onWithdrawalPageChanged,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UnderlineTabs extends StatelessWidget {
  final int selectedTab;
  final ValueChanged<int> onTabChanged;

  const _UnderlineTabs({
    required this.selectedTab,
    required this.onTabChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _TabButton(
            label: 'Consultation History'.tr,
            isActive: selectedTab == 0,
            onTap: () => onTabChanged(0),
          ),
        ),
        Expanded(
          child: _TabButton(
            label: 'Withdrawal History'.tr,
            isActive: selectedTab == 1,
            onTap: () => onTabChanged(1),
          ),
        ),
      ],
    );
  }
}

class _TabButton extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _TabButton({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 12.h),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isActive ? const Color(0xFF3B82F6) : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        alignment: Alignment.center,
        child: CustomText(
          text: label,
          fontSize: FontConstants.font_12,
          weight: FontWeightConstants.medium,
          color:
              isActive
                  ? const Color(0xFF3B82F6)
                  : context.textSecondaryColor(const Color(0xFF6B7280)),
        ),
      ),
    );
  }
}

class _PeriodSummary extends StatelessWidget {
  final String totalLabel;
  final String totalValue;
  final String countLabel;
  final String countValue;

  const _PeriodSummary({
    required this.totalLabel,
    required this.totalValue,
    required this.countLabel,
    required this.countValue,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: context.themed(const Color(0xFFEFF6FF), darkSurfaceAltColor),
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomText(
                text: totalLabel,
                fontSize: FontConstants.font_12,
                color: context.textSecondaryColor(const Color(0xFF4B5563)),
              ),
              SizedBox(height: 2.h),
              CustomText(
                text: totalValue,
                fontSize: FontConstants.font_16,
                weight: FontWeightConstants.bold,
                color: const Color(0xFF3B82F6),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              CustomText(
                text: countLabel,
                fontSize: FontConstants.font_12,
                color: context.textSecondaryColor(const Color(0xFF4B5563)),
              ),
              SizedBox(height: 2.h),
              CustomText(
                text: countValue,
                fontSize: FontConstants.font_16,
                weight: FontWeightConstants.semiBold,
                color: context.themed(const Color(0xFF111827), Colors.white),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DatePickerField extends StatelessWidget {
  final DateTime? date;
  final ValueChanged<DateTime?> onDateSelected;

  const _DatePickerField({
    required this.date,
    required this.onDateSelected,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: date ?? DateTime.now(),
          firstDate: DateTime(2020),
          lastDate: DateTime(2100),
        );
        if (picked != null) {
          onDateSelected(picked);
        }
      },
      child: Container(
        height: 36.h,
        padding: EdgeInsets.symmetric(horizontal: 12.w),
        decoration: BoxDecoration(
          color: context.surfaceAltColor(Colors.white),
          borderRadius: BorderRadius.circular(8.r),
          border: Border.all(
            color: context.borderThemeColor(const Color(0xFFD1D5DB)),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            CustomText(
              text: RevenueFormatters.formatDatePicker(date),
              fontSize: FontConstants.font_12,
              color:
                  date != null
                      ? context.themed(Colors.black87, Colors.white)
                      : context.textSecondaryColor(const Color(0xFF6B7280)),
            ),
            Icon(
              Icons.calendar_today,
              size: 16.sp,
              color: context.textSecondaryColor(const Color(0xFF6B7280)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConsultationFilters extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onChanged;

  const _ConsultationFilters({
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _FilterChip(
            label: 'All'.tr,
            isActive: selected == 'All',
            onTap: () => onChanged('All'),
          ),
          SizedBox(width: 8.w),
          _FilterChip(
            label: 'Completed'.tr,
            isActive: selected == 'Completed',
            onTap: () => onChanged('Completed'),
          ),
          SizedBox(width: 8.w),
          _FilterChip(
            label: 'Pending'.tr,
            isActive: selected == 'Pending',
            onTap: () => onChanged('Pending'),
          ),
          SizedBox(width: 8.w),
          _FilterChip(
            label: 'Cancelled'.tr,
            isActive: selected == 'Cancelled',
            onTap: () => onChanged('Cancelled'),
          ),
          SizedBox(width: 8.w),
          _FilterChip(
            label: 'No Show'.tr,
            isActive: selected == 'No Show',
            onTap: () => onChanged('No Show'),
          ),
        ],
      ),
    );
  }
}

class _WithdrawalFilters extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onChanged;

  const _WithdrawalFilters({
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _FilterChip(
          label: 'All'.tr,
          isActive: selected == 'All',
          onTap: () => onChanged('All'),
        ),
        SizedBox(width: 8.w),
        _FilterChip(
          label: 'Completed'.tr,
          isActive: selected == 'Completed',
          onTap: () => onChanged('Completed'),
        ),
        SizedBox(width: 8.w),
        _FilterChip(
          label: 'Processing'.tr,
          isActive: selected == 'Processing',
          onTap: () => onChanged('Processing'),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
        decoration: BoxDecoration(
          color:
              isActive
                  ? primaryColorConsulor
                  : context.surfaceAltColor(const Color(0xFFF3F4F6)),
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: CustomText(
          text: label,
          fontSize: FontConstants.font_13,
          weight: FontWeightConstants.medium,
          color:
              isActive
                  ? Colors.white
                  : context.themed(const Color(0xFF374151), Colors.white),
        ),
      ),
    );
  }
}

class _ConsultationList extends StatelessWidget {
  final List<ConsultationHistoryItem> items;
  final int currentPage;
  final int itemsPerPage;
  final ValueChanged<int> onPageChanged;

  const _ConsultationList({
    required this.items,
    required this.currentPage,
    required this.itemsPerPage,
    required this.onPageChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return _EmptyHistory(message: 'No consultation history found'.tr);
    }

    final totalPages = (items.length / itemsPerPage).ceil();
    final startIndex = (currentPage - 1) * itemsPerPage;
    final endIndex = (startIndex + itemsPerPage).clamp(0, items.length);
    final pageItems = items.sublist(startIndex, endIndex);

    return Column(
      children: [
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: pageItems.length,
          separatorBuilder: (_, __) => Divider(height: 1, color: lightGREY),
          itemBuilder: (context, index) {
            return _ConsultationRow(item: pageItems[index]);
          },
        ),
        if (items.length > itemsPerPage)
          RevenuePaginationControls(
            totalPages: totalPages,
            totalItems: items.length,
            currentPage: currentPage,
            onPageChanged: onPageChanged,
          ),
      ],
    );
  }
}

class _WithdrawalList extends StatelessWidget {
  final List<WithdrawHistoryItem> items;
  final int currentPage;
  final int itemsPerPage;
  final ValueChanged<int> onPageChanged;

  const _WithdrawalList({
    required this.items,
    required this.currentPage,
    required this.itemsPerPage,
    required this.onPageChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return _EmptyHistory(message: 'No withdrawal history found'.tr);
    }

    final totalPages = (items.length / itemsPerPage).ceil();
    final startIndex = (currentPage - 1) * itemsPerPage;
    final endIndex = (startIndex + itemsPerPage).clamp(0, items.length);
    final pageItems = items.sublist(startIndex, endIndex);

    return Column(
      children: [
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: pageItems.length,
          separatorBuilder:
              (_, __) =>
                  Divider(height: 1, color: context.borderThemeColor()),
          itemBuilder: (context, index) {
            return _WithdrawalRow(item: pageItems[index]);
          },
        ),
        if (items.length > itemsPerPage)
          RevenuePaginationControls(
            totalPages: totalPages,
            totalItems: items.length,
            currentPage: currentPage,
            onPageChanged: onPageChanged,
          ),
      ],
    );
  }
}

class _ConsultationRow extends StatelessWidget {
  final ConsultationHistoryItem item;

  const _ConsultationRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final badge = _consultationBadge(item);
    final formattedDate = RevenueFormatters.formatHistoryDate(item.date);

    return Padding(
      padding: EdgeInsets.symmetric(vertical: 12.h),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomText(
                      text: formattedDate,
                      fontSize: FontConstants.font_12,
                      weight: FontWeightConstants.medium,
                      color: context.themed(
                        const Color(0xFF111827),
                        Colors.white,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    CustomText(
                      text: item.formattedTimeRange,
                      fontSize: FontConstants.font_12,
                      color: context.textSecondaryColor(
                        const Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),
              _StatusBadge(text: badge.label, colors: badge),
            ],
          ),
          SizedBox(height: 8.h),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomText(
                      text:
                          '${'Client:'.tr} ${item.user.displayName.isNotEmpty ? item.user.displayName : 'N/A'.tr}',
                      fontSize: FontConstants.font_12,
                      color: context.textSecondaryColor(
                        const Color(0xFF4B5563),
                      ),
                    ),
                    CustomText(
                      text:
                          '${item.durationInMinutes} ${'min ×'.tr} ${item.methodCoins} ${'coins/min'.tr}',
                      fontSize: FontConstants.font_12,
                      color: context.textSecondaryColor(
                        const Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),
              CustomText(
                text:
                    '${RevenueFormatters.formatCoins(item.reservedCoins)} ${'coins'.tr}',
                fontSize: FontConstants.font_16,
                weight: FontWeightConstants.bold,
                color: context.themed(const Color(0xFF111827), Colors.white),
              ),
            ],
          ),
        ],
      ),
    );
  }

  _StatusBadgeStyle _consultationBadge(ConsultationHistoryItem item) {
    switch (item.status.toLowerCase()) {
      case 'completed':
      case 'confirmed':
        return _StatusBadgeStyle(
          label: 'Completed'.tr,
          bg: const Color(0xFFD1FAE5),
          fg: const Color(0xFF059669),
        );
      case 'no_show':
        return _StatusBadgeStyle(
          label: 'No Show'.tr,
          bg: const Color(0xFFE0E7FF),
          fg: const Color(0xFF3730A3),
        );
      case 'upcoming':
      case 'pending':
        return _StatusBadgeStyle(
          label: 'Pending'.tr,
          bg: const Color(0xFFFEF9C3),
          fg: const Color(0xFF854D0E),
        );
      case 'cancelled':
      case 'canceled':
        return _StatusBadgeStyle(
          label: 'Cancelled'.tr,
          bg: const Color(0xFFFEE2E2),
          fg: const Color(0xFFDC2626),
        );
      default:
        return _StatusBadgeStyle(
          label: 'Unsettled'.tr,
          bg: const Color(0xFFF3F4F6),
          fg: const Color(0xFF6B7280),
        );
    }
  }
}

class _WithdrawalRow extends StatelessWidget {
  final WithdrawHistoryItem item;

  const _WithdrawalRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final badge = _withdrawalBadge(item);
    final dateLabel = RevenueFormatters.formatHistoryDate(
      item.displayDateRaw.split(' ').first,
    );
    final statusLabel =
        item.isCompleted
            ? 'Completed'.tr
            : item.isPending
            ? 'Request'.tr
            : item.isRejected
            ? 'Rejected'.tr
            : item.status;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: 12.h),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomText(
                      text: dateLabel,
                      fontSize: FontConstants.font_12,
                      weight: FontWeightConstants.medium,
                      color: context.themed(
                        const Color(0xFF111827),
                        Colors.white,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    CustomText(
                      text: statusLabel,
                      fontSize: FontConstants.font_12,
                      color: context.textSecondaryColor(
                        const Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),
              _StatusBadge(text: badge.label, colors: badge),
            ],
          ),
          SizedBox(height: 8.h),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomText(
                      text:
                          '${'Amount:'.tr} ${RevenueFormatters.formatCoins(item.coins)} ${'coins'.tr}',
                      fontSize: FontConstants.font_12,
                      color: context.textSecondaryColor(
                        const Color(0xFF4B5563),
                      ),
                    ),
                    CustomText(
                      text:
                          '${'Fee:'.tr} ${RevenueFormatters.formatSettlementKrw(item.fee)}',
                      fontSize: FontConstants.font_12,
                      color: context.textSecondaryColor(
                        const Color(0xFF4B5563),
                      ),
                    ),
                  ],
                ),
              ),
              CustomText(
                text: RevenueFormatters.formatSettlementKrw(item.netAmount),
                fontSize: FontConstants.font_16,
                weight: FontWeightConstants.bold,
                color: context.themed(const Color(0xFF111827), Colors.white),
              ),
            ],
          ),
        ],
      ),
    );
  }

  _StatusBadgeStyle _withdrawalBadge(WithdrawHistoryItem item) {
    if (item.isCompleted) {
      return _StatusBadgeStyle(
        label: 'Complete'.tr,
        bg: const Color(0xFFD1FAE5),
        fg: const Color(0xFF059669),
      );
    }
    if (item.isRejected) {
      return _StatusBadgeStyle(
        label: 'Rejected'.tr,
        bg: const Color(0xFFFEE2E2),
        fg: const Color(0xFFDC2626),
      );
    }
    return _StatusBadgeStyle(
      label: 'Processing'.tr,
      bg: const Color(0xFFFEF9C3),
      fg: const Color(0xFF854D0E),
    );
  }
}

class _StatusBadgeStyle {
  final String label;
  final Color bg;
  final Color fg;

  const _StatusBadgeStyle({
    required this.label,
    required this.bg,
    required this.fg,
  });
}

class _StatusBadge extends StatelessWidget {
  final String text;
  final _StatusBadgeStyle colors;

  const _StatusBadge({required this.text, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(9999),
      ),
      child: CustomText(
        text: text,
        fontSize: FontConstants.font_12,
        weight: FontWeightConstants.medium,
        color: colors.fg,
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  final String message;

  const _EmptyHistory({required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.all(32.h),
      child: Center(
        child: CustomText(
          text: message,
          fontSize: FontConstants.font_14,
          color: context.textSecondaryColor(Colors.grey[600]!),
        ),
      ),
    );
  }
}

class RevenuePaginationControls extends StatelessWidget {
  final int totalPages;
  final int totalItems;
  final int currentPage;
  final ValueChanged<int> onPageChanged;

  const RevenuePaginationControls({
    super.key,
    required this.totalPages,
    required this.totalItems,
    required this.currentPage,
    required this.onPageChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(top: 12.h),
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: context.surfaceAltColor(Colors.grey.shade50),
        border: Border(top: BorderSide(color: context.borderThemeColor())),
      ),
      child: Row(
        children: [
          Flexible(
            flex: 2,
            child: Text(
              '${"Page".tr} $currentPage / $totalPages ($totalItems ${"items".tr})',
              style: TextStyle(
                fontSize: FontConstants.font_12,
                color: context.textSecondaryColor(Colors.grey.shade700),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(width: 8.w),
          Flexible(
            flex: 3,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed:
                        currentPage > 1
                            ? () => onPageChanged(currentPage - 1)
                            : null,
                    color:
                        currentPage > 1 ? primaryColorConsulor : Colors.grey,
                    padding: EdgeInsets.all(4.w),
                    constraints: BoxConstraints(minWidth: 32.w, minHeight: 32.h),
                  ),
                  ...List.generate(totalPages > 5 ? 5 : totalPages, (index) {
                    int pageNumber;
                    if (totalPages <= 5) {
                      pageNumber = index + 1;
                    } else if (currentPage <= 3) {
                      pageNumber = index + 1;
                    } else if (currentPage >= totalPages - 2) {
                      pageNumber = totalPages - 4 + index;
                    } else {
                      pageNumber = currentPage - 2 + index;
                    }

                    final isCurrentPage = pageNumber == currentPage;
                    return GestureDetector(
                      onTap: () => onPageChanged(pageNumber),
                      child: Container(
                        width: 32.w,
                        height: 32.h,
                        margin: EdgeInsets.symmetric(horizontal: 2.w),
                        decoration: BoxDecoration(
                          color:
                              isCurrentPage
                                  ? primaryColorConsulor
                                  : Colors.transparent,
                          borderRadius: BorderRadius.circular(8.r),
                          border: Border.all(
                            color:
                                isCurrentPage
                                    ? primaryColorConsulor
                                    : context.borderThemeColor(
                                      Colors.grey.shade300,
                                    ),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: CustomText(
                          text: '$pageNumber',
                          fontSize: FontConstants.font_12,
                          color:
                              isCurrentPage
                                  ? Colors.white
                                  : context.textSecondaryColor(
                                    Colors.grey.shade700,
                                  ),
                          weight:
                              isCurrentPage
                                  ? FontWeightConstants.semiBold
                                  : FontWeightConstants.regular,
                        ),
                      ),
                    );
                  }),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed:
                        currentPage < totalPages
                            ? () => onPageChanged(currentPage + 1)
                            : null,
                    color:
                        currentPage < totalPages
                            ? primaryColorConsulor
                            : Colors.grey,
                    padding: EdgeInsets.all(4.w),
                    constraints: BoxConstraints(minWidth: 32.w, minHeight: 32.h),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
