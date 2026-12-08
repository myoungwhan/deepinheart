class ClientDetailsResponse {
  final bool success;
  final String message;
  final ClientDetailsData? data;

  ClientDetailsResponse({
    required this.success,
    required this.message,
    this.data,
  });

  factory ClientDetailsResponse.fromJson(Map<String, dynamic> json) {
    return ClientDetailsResponse(
      success: json['success'] ?? false,
      message: json['message']?.toString() ?? '',
      data: json['data'] != null
          ? ClientDetailsData.fromJson(json['data'] as Map<String, dynamic>)
          : null,
    );
  }
}

class ClientDetailsData {
  final ClientSummary client;
  final double averageRating;
  final int noShowCount;
  final bool isBlocked;
  final List<RecentSession> recentSessions;

  ClientDetailsData({
    required this.client,
    required this.averageRating,
    required this.noShowCount,
    required this.isBlocked,
    required this.recentSessions,
  });

  ClientDetailsData copyWith({bool? isBlocked}) {
    return ClientDetailsData(
      client: client,
      averageRating: averageRating,
      noShowCount: noShowCount,
      isBlocked: isBlocked ?? this.isBlocked,
      recentSessions: recentSessions,
    );
  }

  factory ClientDetailsData.fromJson(Map<String, dynamic> json) {
    return ClientDetailsData(
      client: ClientSummary.fromJson(json['client'] ?? {}),
      averageRating: _parseDouble(json['average_rating']),
      noShowCount: _parseInt(json['no_show_count']),
      isBlocked: json['is_blocked'] == true || json['is_blocked'] == 1,
      recentSessions: (json['recent_sessions'] as List<dynamic>?)
              ?.map((e) => RecentSession.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  static double _parseDouble(dynamic value) {
    if (value == null) return 0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0;
  }

  static int _parseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    return int.tryParse(value.toString()) ?? 0;
  }
}

class ClientSummary {
  final int id;
  final String name;
  final String nickName;
  final String? image;
  final bool isRegular;
  final int totalSessions;

  ClientSummary({
    required this.id,
    required this.name,
    this.nickName = '',
    this.image,
    required this.isRegular,
    required this.totalSessions,
  });

  String get displayName {
    final nick = nickName.trim();
    if (nick.isNotEmpty) return nick;
    return name.trim();
  }

  factory ClientSummary.fromJson(Map<String, dynamic> json) {
    final imageValue = json['image']?.toString();
    return ClientSummary(
      id: json['id'] is int ? json['id'] : int.tryParse('${json['id']}') ?? 0,
      name: json['name']?.toString() ?? '',
      nickName: json['nick_name']?.toString() ?? '',
      image: imageValue != null && imageValue.isNotEmpty ? imageValue : null,
      isRegular: json['is_regular'] == true || json['is_regular'] == 1,
      totalSessions: json['total_sessions'] is int
          ? json['total_sessions']
          : int.tryParse('${json['total_sessions']}') ?? 0,
    );
  }

  String get initial => name.isNotEmpty ? name[0].toUpperCase() : '?';
}

class RecentSession {
  final String dateLabel;
  final String? timeLabel;
  final String? durationLabel;
  final String? startTime;
  final String? endTime;
  final String category;
  final double? rating;

  RecentSession({
    required this.dateLabel,
    this.timeLabel,
    this.durationLabel,
    this.startTime,
    this.endTime,
    required this.category,
    this.rating,
  });

  factory RecentSession.fromJson(Map<String, dynamic> json) {
    final ratingValue = json['rating'];
    double? rating;
    if (ratingValue != null && ratingValue != -1) {
      rating = ratingValue is num
          ? ratingValue.toDouble()
          : double.tryParse(ratingValue.toString());
    }
    return RecentSession(
      dateLabel: json['date_label']?.toString() ?? '',
      timeLabel: json['time_label']?.toString(),
      durationLabel: json['duration_label']?.toString(),
      startTime: json['start_time']?.toString(),
      endTime: json['end_time']?.toString(),
      category: json['category']?.toString() ?? '',
      rating: rating,
    );
  }
}
