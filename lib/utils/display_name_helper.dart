import 'package:get/get.dart';

/// Prefer nickname when set; otherwise fall back to legal name.
abstract final class DisplayNameHelper {
  static String preferNickname(
    String? nickName,
    String? name, {
    String? fallback,
  }) {
    final nick = nickName?.trim() ?? '';
    if (nick.isNotEmpty) return nick;
    final n = name?.trim() ?? '';
    if (n.isNotEmpty) return n;
    return fallback ?? 'User'.tr;
  }
}
