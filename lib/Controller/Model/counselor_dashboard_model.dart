class CounselorDashboardModel {
  final bool success;
  final String message;
  final CounselorDashboardData data;

  CounselorDashboardModel({
    required this.success,
    required this.message,
    required this.data,
  });

  factory CounselorDashboardModel.fromJson(Map<String, dynamic> json) {
    return CounselorDashboardModel(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      data: CounselorDashboardData.fromJson(json['data'] ?? {}),
    );
  }

  Map<String, dynamic> toJson() {
    return {'success': success, 'message': message, 'data': data.toJson()};
  }
}

class CounselorDashboardData {
  final int todaySession;
  final String todaySessionTime;
  final int weeklySession;
  final RevenueData revenue;
  final num rating;
  final num rating_count;

  CounselorDashboardData({
    required this.todaySession,
    required this.todaySessionTime,
    required this.weeklySession,
    required this.revenue,
    required this.rating,
    required this.rating_count,
  });

  factory CounselorDashboardData.fromJson(Map<String, dynamic> json) {
    return CounselorDashboardData(
      todaySession: json['today_session'] ?? 0,
      todaySessionTime: json['today_session_time'] ?? '0 hrs 0 mins',
      weeklySession: json['weekly_session'] ?? 0,
      revenue: RevenueData.fromJson(json['revenue'] ?? {}),
      rating: double.tryParse(json['rating'].toString()) ?? 0.0,
      rating_count: json['rating_count'] ?? 0,
    );
  }

  CounselorDashboardData copyWith({
    int? todaySession,
    String? todaySessionTime,
    int? weeklySession,
    RevenueData? revenue,
    num? rating,
    num? rating_count,
  }) {
    return CounselorDashboardData(
      todaySession: todaySession ?? this.todaySession,
      todaySessionTime: todaySessionTime ?? this.todaySessionTime,
      weeklySession: weeklySession ?? this.weeklySession,
      revenue: revenue ?? this.revenue,
      rating: rating ?? this.rating,
      rating_count: rating_count ?? this.rating_count,
    );
  }

  /// Parses `"X hrs Y mins"` into total minutes.
  static int parseSessionTimeToMinutes(String value) {
    final hoursMatch = RegExp(
      r'(\d+)\s*hrs?',
      caseSensitive: false,
    ).firstMatch(value);
    final minsMatch = RegExp(
      r'(\d+)\s*mins?',
      caseSensitive: false,
    ).firstMatch(value);
    final hours = int.tryParse(hoursMatch?.group(1) ?? '') ?? 0;
    final mins = int.tryParse(minsMatch?.group(1) ?? '') ?? 0;
    return hours * 60 + mins;
  }

  /// Formats total minutes as `"X hrs Y mins"`.
  static String formatSessionTimeFromMinutes(int totalMinutes) {
    final safe = totalMinutes < 0 ? 0 : totalMinutes;
    final hours = safe ~/ 60;
    final mins = safe % 60;
    return '$hours hrs $mins mins';
  }

  Map<String, dynamic> toJson() {
    return {
      'today_session': todaySession,
      'today_session_time': todaySessionTime,
      'weekly_session': weeklySession,
      'revenue': revenue.toJson(),
      'rating': rating,
      'rating_count': rating_count,
    };
  }
}

class RevenueData {
  final num daily;
  final num weekly;
  final num monthly;
  final num dailyVsYesterday;
  final num weeklyVsLastWeek;
  final num monthlyVsLastMonth;

  RevenueData({
    required this.daily,
    required this.weekly,
    required this.monthly,
    required this.dailyVsYesterday,
    required this.weeklyVsLastWeek,
    required this.monthlyVsLastMonth,
  });

  factory RevenueData.fromJson(Map<String, dynamic> json) {
    return RevenueData(
      daily: _parseToNum(json['daily']),
      weekly: _parseToNum(json['weekly']),
      monthly: _parseToNum(json['monthly']),
      dailyVsYesterday: _parseToNum(json['daily_vs_yesterday']),
      weeklyVsLastWeek: _parseToNum(json['weekly_vs_last_week']),
      monthlyVsLastMonth: _parseToNum(json['monthly_vs_last_month']),
    );
  }

  RevenueData copyWith({
    num? daily,
    num? weekly,
    num? monthly,
    num? dailyVsYesterday,
    num? weeklyVsLastWeek,
    num? monthlyVsLastMonth,
  }) {
    return RevenueData(
      daily: daily ?? this.daily,
      weekly: weekly ?? this.weekly,
      monthly: monthly ?? this.monthly,
      dailyVsYesterday: dailyVsYesterday ?? this.dailyVsYesterday,
      weeklyVsLastWeek: weeklyVsLastWeek ?? this.weeklyVsLastWeek,
      monthlyVsLastMonth: monthlyVsLastMonth ?? this.monthlyVsLastMonth,
    );
  }

  /// Helper method to parse string or number to num
  /// Handles both string and numeric values from API
  static num _parseToNum(dynamic value) {
    if (value == null) return 0;

    // If already a number, return it
    if (value is num) return value;

    // If it's a string, try to parse it
    if (value is String) {
      // Remove any whitespace
      final trimmed = value.trim();
      if (trimmed.isEmpty) return 0;

      // Try to parse as double first (handles decimals)
      final parsed = num.tryParse(trimmed);
      if (parsed != null) return parsed;

      // If parsing fails, return 0
      return 0;
    }

    // For any other type, try to convert to num
    try {
      return num.parse(value.toString());
    } catch (e) {
      return 0;
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'daily': daily,
      'daily_vs_yesterday': dailyVsYesterday,
      'weekly': weekly,
      'weekly_vs_last_week': weeklyVsLastWeek,
      'monthly': monthly,
      'monthly_vs_last_month': monthlyVsLastMonth,
    };
  }

  /// Get revenue value based on time period
  num getRevenueByPeriod(String period) {
    switch (period.toLowerCase()) {
      case 'day':
      case 'daily':
        return daily;
      case 'week':
      case 'weekly':
        return weekly;
      case 'month':
      case 'monthly':
        return monthly;
      default:
        return daily;
    }
  }
}
