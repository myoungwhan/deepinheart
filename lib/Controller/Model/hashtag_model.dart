// To parse this JSON data, do
//
//     final hashtagModel = hashtagModelFromJson(jsonString);

import 'dart:convert';

import 'package:deepinheart/Controller/locale_controller.dart';

HashtagModel hashtagModelFromJson(String str) =>
    HashtagModel.fromJson(json.decode(str));

String hashtagModelToJson(HashtagModel data) => json.encode(data.toJson());

class HashtagModel {
  bool success;
  String message;
  List<HashTagData> data;

  HashtagModel({
    required this.success,
    required this.message,
    required this.data,
  });

  factory HashtagModel.fromJson(Map<String, dynamic> json) => HashtagModel(
    success: json["success"],
    message: json["message"],
    data: List<HashTagData>.from(
      json["data"].map((x) => HashTagData.fromJson(x)),
    ),
  );

  Map<String, dynamic> toJson() => {
    "success": success,
    "message": message,
    "data": List<dynamic>.from(data.map((x) => x.toJson())),
  };
}

class HashTagData {
  int id;
  String name;
  String explanation;
  int isUse;
  int priority;
  int? counselorId;

  HashTagData({
    required this.id,
    required this.name,
    required this.explanation,
    required this.isUse,
    required this.priority,
    this.counselorId,
  });

  static String _parseName(dynamic rawName) {
    if (rawName == null) return '';
    if (rawName is String) return rawName;
    if (rawName is Map) {
      final normalized = _normalizeTranslationKeys(
        rawName.map((key, value) => MapEntry(key.toString(), value?.toString() ?? '')),
      );
      final lang = LocalizationService.getApiLanguageCode();
      final fallbackLang = lang == 'ko' ? 'en' : 'ko';
      final primary = normalized[lang]?.trim() ?? '';
      if (primary.isNotEmpty) return primary;
      final fallback = normalized[fallbackLang]?.trim() ?? '';
      if (fallback.isNotEmpty) return fallback;
      for (final value in normalized.values) {
        if (value.trim().isNotEmpty) return value.trim();
      }
    }
    return rawName.toString();
  }

  static Map<String, String> _normalizeTranslationKeys(
    Map<String, String> translations,
  ) {
    var ko = translations['ko']?.trim() ?? '';
    var en = translations['en']?.trim() ?? '';

    if (ko.isNotEmpty && en.isNotEmpty) {
      final koHasHangul = _containsHangul(ko);
      final enHasHangul = _containsHangul(en);
      if (enHasHangul && !koHasHangul) {
        return {'ko': en, 'en': ko};
      }
      return {'ko': ko, 'en': en};
    }

    if (ko.isEmpty && en.isNotEmpty) {
      if (_containsHangul(en)) return {'ko': en};
      return {'en': en};
    }

    if (en.isEmpty && ko.isNotEmpty) {
      if (!_containsHangul(ko)) return {'en': ko};
      return {'ko': ko};
    }

    return translations;
  }

  static bool _containsHangul(String value) {
    return RegExp(r'[\uAC00-\uD7AF]').hasMatch(value);
  }

  factory HashTagData.fromJson(Map<String, dynamic> json) => HashTagData(
    id: json["id"],
    name: _parseName(json["name"]),
    explanation: json["explanation"]?.toString() ?? '',
    isUse: json["is_use"],
    priority: json["priority"],
    counselorId: json["counselor_id"],
  );

  Map<String, dynamic> toJson() => {
    "id": id,
    "name": name,
    "explanation": explanation,
    "is_use": isUse,
    "priority": priority,
    if (counselorId != null) "counselor_id": counselorId,
  };
}
