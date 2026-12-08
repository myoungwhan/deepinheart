import 'package:deepinheart/utils/bool_parse_helper.dart';

class RevenueStatementsModel {
  final bool success;
  final String message;
  final RevenueStatementsData data;

  RevenueStatementsModel({
    required this.success,
    required this.message,
    required this.data,
  });

  factory RevenueStatementsModel.fromJson(Map<String, dynamic> json) {
    return RevenueStatementsModel(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      data: RevenueStatementsData.fromJson(json['data'] ?? {}),
    );
  }
}

class RevenueStatementsData {
  final int accumulatedCoins;
  final int coinToRevenue;
  final int thisMonthRevenue;
  final int thisMonthCoins;
  final int lastMonthCoins;
  int withdrawable_coins;
  final int lockedCoins;
  final ActivityStatistics? activityStatistics;
  final List<ConsultationHistoryItem> consultationHistory;
  final List<WithdrawHistoryItem> withdrawHistory;

  RevenueStatementsData({
    required this.accumulatedCoins,
    required this.coinToRevenue,
    required this.thisMonthRevenue,
    required this.thisMonthCoins,
    required this.lastMonthCoins,
    required this.consultationHistory,
    required this.withdrawHistory,
    required this.withdrawable_coins,
    this.lockedCoins = 0,
    this.activityStatistics,
  });

  factory RevenueStatementsData.fromJson(Map<String, dynamic> json) {
    return RevenueStatementsData(
      accumulatedCoins: json['accumulated_coins'] ?? 0,
      coinToRevenue: json['coin_to_revenue'] ?? 0,
      thisMonthRevenue: json['this_month_revenue'] ?? 0,
      thisMonthCoins: json['this_month_coins'] ?? 0,
      lastMonthCoins: json['last_month_coins'] ?? 0,
      withdrawable_coins: json['withdrawable_coins'] ?? 0,
      lockedCoins: json['locked_coins'] ?? 0,
      activityStatistics: json['activity_statistics'] != null
          ? ActivityStatistics.fromJson(
              json['activity_statistics'] as Map<String, dynamic>,
            )
          : null,
      consultationHistory:
          (json['consultation_history'] as List<dynamic>?)
              ?.map((e) => ConsultationHistoryItem.fromJson(e))
              .toList() ??
          [],
      withdrawHistory:
          (json['withdraw_history'] as List<dynamic>?)
              ?.map((e) => WithdrawHistoryItem.fromJson(e))
              .toList() ??
          [],
    );
  }
}

class ActivityStatistics {
  final int totalConsultation;
  final int totalRevenue;
  final int totalConsultationTime;
  final int averageConsultationTime;

  ActivityStatistics({
    required this.totalConsultation,
    required this.totalRevenue,
    required this.totalConsultationTime,
    required this.averageConsultationTime,
  });

  factory ActivityStatistics.fromJson(Map<String, dynamic> json) {
    return ActivityStatistics(
      totalConsultation: json['total_consultation'] ?? 0,
      totalRevenue: json['total_revenue'] ?? 0,
      totalConsultationTime: json['total_consultation_time'] ?? 0,
      averageConsultationTime: json['average_consultation_time'] ?? 0,
    );
  }
}

class ConsultationHistoryItem {
  final int id;
  final String date;
  final String status;
  final String counselorStatus;
  final String method;
  final int methodCoins;
  final String? consultationContent;
  final String type;
  final String? startTime;
  final String? endTime;
  final int? durationMinutes;
  final int reservedCoins;
  final String channelId;
  final int rating;
  final ConsultationPerson counselor;
  final ConsultationPerson user;
  final TimeSlotInfo? timeSlot;
  bool isTroat;

  ConsultationHistoryItem({
    required this.id,
    required this.date,
    required this.status,
    required this.counselorStatus,
    required this.method,
    required this.methodCoins,
    this.consultationContent,
    required this.type,
    this.startTime,
    this.endTime,
    this.durationMinutes,
    required this.reservedCoins,
    required this.channelId,
    required this.rating,
    required this.counselor,
    required this.user,
    this.timeSlot,
    required this.isTroat,
  });

  factory ConsultationHistoryItem.fromJson(Map<String, dynamic> json) {
    return ConsultationHistoryItem(
      id: json['id'] ?? 0,
      date: json['date'] ?? '',
      status: json['status'] ?? '',
      counselorStatus: json['counselor_status'] ?? '',
      method: json['method'] ?? '',
      methodCoins: json['method_coins'] ?? 0,
      consultationContent: json['counsultaion_content'],
      type: json['type'] ?? '',
      startTime: json['start_time'],
      endTime: json['end_time'],
      durationMinutes: json['duration_minutes'] is int
          ? json['duration_minutes'] as int
          : int.tryParse(json['duration_minutes']?.toString() ?? ''),
      reservedCoins: json['reserved_coins'] ?? 0,
      channelId: json['chanel_id'] ?? '',
      rating: json['rating'] ?? -1,
      counselor: ConsultationPerson.fromJson(json['counselor'] ?? {}),
      user: ConsultationPerson.fromJson(json['user'] ?? {}),
      isTroat: parseApiBool(json['is_tarot']),
      timeSlot:
          json['time_slot'] != null
              ? TimeSlotInfo.fromJson(json['time_slot'])
              : null,
    );
  }

  /// Check if this is a consult_now type
  bool get isConsultNow => type.toLowerCase() == 'consult_now';

  /// Check if this is an appointment type
  bool get isAppointment => type.toLowerCase() == 'appointment';

  /// Check if completed
  bool get isCompleted =>
      status.toLowerCase() == 'confirmed' ||
      status.toLowerCase() == 'completed';

  /// Check if pending/upcoming
  bool get isPending =>
      status.toLowerCase() == 'pending' || status.toLowerCase() == 'upcoming';

  /// Check if cancelled
  bool get isCancelled =>
      status.toLowerCase() == 'cancelled' || status.toLowerCase() == 'canceled';

  /// User missed the scheduled session (auto no-show fee).
  bool get isNoShow => status.toLowerCase() == 'no_show';

  /// Earned income for counselor (completed session or no-show fee).
  bool get isEarnedIncome => isCompleted || isNoShow;

  /// Get formatted method name
  String get methodDisplayName {
    switch (method.toLowerCase()) {
      case 'chat':
        return 'Chat';
      case 'video_call':
        return 'Video Call';
      case 'voice_call':
        return 'Voice Call';
      default:
        return method;
    }
  }

  /// Get formatted date
  String get formattedDate {
    try {
      final parts = date.split('-');
      if (parts.length == 3) {
        return '${parts[2]}/${parts[1]}/${parts[0]}';
      }
      return date;
    } catch (e) {
      return date;
    }
  }

  /// Get formatted time range
  String get formattedTimeRange {
    if (startTime != null && endTime != null) {
      final start = _formatTime(startTime!);
      final end = _formatTime(endTime!);
      return '$start - $end';
    } else if (timeSlot != null) {
      return timeSlot!.displayTime;
    }
    return 'N/A';
  }

  String _formatTime(String time) {
    try {
      final parts = time.split(':');
      if (parts.length >= 2) {
        final hour = int.parse(parts[0]);
        final minute = parts[1];
        final period = hour >= 12 ? 'PM' : 'AM';
        final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
        return '$displayHour:$minute $period';
      }
      return time;
    } catch (e) {
      return time;
    }
  }

  /// Check if has rating
  bool get hasRating => rating > 0;

  /// Matches confirmed completed consultations used for admin activity stats.
  bool get qualifiesForActivityStats =>
      status.toLowerCase() == 'confirmed' &&
      startTime != null &&
      startTime!.isNotEmpty &&
      endTime != null &&
      endTime!.isNotEmpty &&
      reservedCoins > 0;

  /// Calculate duration in minutes
  int get durationInMinutes {
    if (durationMinutes != null) {
      return durationMinutes!;
    }

    if (startTime == null || endTime == null) return 0;
    try {
      final start = DateTime.parse('2000-01-01 $startTime');
      var end = DateTime.parse('2000-01-01 $endTime');
      if (!end.isAfter(start)) {
        end = end.add(const Duration(days: 1));
      }
      return end.difference(start).inMinutes;
    } catch (e) {
      return 0;
    }
  }
}

class ConsultationPerson {
  final int id;
  final String name;
  final String nickName;
  final String image;

  ConsultationPerson({
    required this.id,
    required this.name,
    this.nickName = '',
    required this.image,
  });

  String get displayName {
    final nick = nickName.trim();
    if (nick.isNotEmpty) return nick;
    return name.trim();
  }

  factory ConsultationPerson.fromJson(Map<String, dynamic> json) {
    return ConsultationPerson(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      nickName: json['nick_name']?.toString() ?? '',
      image: json['image'] ?? '',
    );
  }

  /// Get initials from name
  String get initials {
    final label = displayName;
    if (label.isEmpty) return '?';
    final parts = label.split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return label[0].toUpperCase();
  }
}

class TimeSlotInfo {
  final int id;
  final String displayTime;
  final bool isActive;

  TimeSlotInfo({
    required this.id,
    required this.displayTime,
    required this.isActive,
  });

  factory TimeSlotInfo.fromJson(Map<String, dynamic> json) {
    return TimeSlotInfo(
      id: json['id'] ?? 0,
      displayTime: json['display_time'] ?? '',
      isActive: json['is_active'] == 1 || json['is_active'] == true,
    );
  }
}

class WithdrawHistoryItem {
  final int id;
  final int counselorId;
  final int coins;
  final int amount;
  final int fee;
  final String status;
  final String createdAt;
  final String? updatedAt;
  final String? settledAt;
  final String? bankAccountSummary;

  WithdrawHistoryItem({
    required this.id,
    required this.counselorId,
    required this.coins,
    required this.amount,
    required this.fee,
    required this.status,
    required this.createdAt,
    this.updatedAt,
    this.settledAt,
    this.bankAccountSummary,
  });

  factory WithdrawHistoryItem.fromJson(Map<String, dynamic> json) {
    final bank = json['bank_account'];
    String? bankSummary;
    if (bank is Map) {
      final bankName = bank['bank_name']?.toString() ?? '';
      final holder = bank['holder_name']?.toString() ?? '';
      final masked = bank['account_number_masked']?.toString() ?? '';
      if (bankName.isNotEmpty || holder.isNotEmpty) {
        bankSummary = [bankName, masked, holder]
            .where((s) => s.trim().isNotEmpty)
            .join(' / ');
      }
    }

    return WithdrawHistoryItem(
      id: json['id'] ?? 0,
      counselorId: json['counselor_id'] ?? 0,
      coins: json['coins'] ?? 0,
      amount: json['amount'] ?? 0,
      fee: json['fee'] ?? 0,
      status: json['status'] ?? '',
      createdAt: json['created_at']?.toString() ?? '',
      updatedAt: json['updated_at']?.toString(),
      settledAt: json['settled_at']?.toString(),
      bankAccountSummary: bankSummary,
    );
  }

  /// Check if pending
  bool get isPending => status.toLowerCase() == 'pending';

  /// Check if completed/approved
  bool get isCompleted =>
      status.toLowerCase() == 'completed' || status.toLowerCase() == 'approved';

  /// Check if rejected
  bool get isRejected => status.toLowerCase() == 'rejected';

  /// Net payout KRW. API `amount` is already net (after fee).
  int get netAmount => amount;

  /// Display date: settled date when approved, otherwise request date.
  String get displayDateRaw =>
      (isCompleted && (settledAt?.isNotEmpty == true))
          ? settledAt!
          : createdAt;

  /// Get formatted date
  String get formattedDate {
    try {
      final parts = displayDateRaw.split(' ');
      if (parts.isNotEmpty) {
        final dateParts = parts[0].split('-');
        if (dateParts.length == 3) {
          return '${dateParts[2]}/${dateParts[1]}/${dateParts[0]}';
        }
      }
      return displayDateRaw;
    } catch (e) {
      return displayDateRaw;
    }
  }

  /// Get formatted time
  String get formattedTime {
    try {
      final parts = displayDateRaw.split(' ');
      if (parts.length >= 2) {
        final timeParts = parts[1].split(':');
        if (timeParts.length >= 2) {
          final hour = int.parse(timeParts[0]);
          final minute = timeParts[1];
          final period = hour >= 12 ? 'PM' : 'AM';
          final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
          return '$displayHour:$minute $period';
        }
      }
      return '';
    } catch (e) {
      return '';
    }
  }
}
