import 'package:get/get.dart';

/// Flattens Laravel validation `data` maps from [ApiResponseTrait::sendError].
String messageFromCouponRegisterApiResult(Map<String, dynamic> result) {
  if (result['success'] == true || result['success'] == 1) {
    final m = result['message']?.toString().trim();
    return (m != null && m.isNotEmpty) ? m : '';
  }

  final raw = result['data'];
  if (raw is Map) {
    final parts = <String>[];
    raw.forEach((key, value) {
      if (value is List) {
        for (final e in value) {
          final s = e?.toString().trim() ?? '';
          if (s.isNotEmpty) {
            parts.add(s);
          }
        }
      } else {
        final s = value?.toString().trim() ?? '';
        if (s.isNotEmpty) {
          parts.add(s);
        }
      }
    });
    if (parts.isNotEmpty) {
      return parts.join('\n');
    }
  }

  for (final key in ['message', 'Message']) {
    final m = result[key]?.toString().trim();
    if (m != null && m.isNotEmpty) {
      return m;
    }
  }

  return '';
}

/// Reads a human-readable error from a parsed API JSON body.
String messageFromCouponRegisterApiJson(Map<String, dynamic> json) {
  final fromData = messageFromCouponRegisterApiResult(json);
  if (fromData.isNotEmpty) {
    return fromData;
  }

  for (final key in ['message', 'Message']) {
    final m = json[key]?.toString().trim();
    if (m != null && m.isNotEmpty) {
      return m;
    }
  }

  return '';
}

bool isCouponAlreadyRegisteredMessage(String raw) {
  final normalized = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  return normalized == 'You have already registered this coupon.' ||
      normalized == 'You have already registered this coupon';
}

/// True when registration succeeded or coupon is already in the wallet.
bool isCouponRegisterSuccess(Map<String, dynamic> result) {
  if (result['alreadyRegistered'] == true) {
    return true;
  }
  if (result['success'] == true || result['success'] == 1) {
    return true;
  }
  final msg = messageFromCouponRegisterApiResult(result);
  if (isCouponAlreadyRegisteredMessage(msg)) {
    return true;
  }
  final top = result['message']?.toString() ?? '';
  return isCouponAlreadyRegisteredMessage(top);
}

/// Maps API English strings to GetX locale keys (EN/KO per app language).
String localizeCouponRegisterMessage(String raw) {
  final message = raw.trim();
  if (message.isEmpty) return '';

  final localeKey = _localeKeyForApiCouponMessage(message);
  if (localeKey != null) {
    return localeKey.tr;
  }

  final translated = message.tr;
  if (translated != message) {
    return translated;
  }

  return message;
}

/// Known [BannerController] / coupon registration API messages → locale map keys.
String? _localeKeyForApiCouponMessage(String message) {
  final normalized = message.replaceAll(RegExp(r'\s+'), ' ').trim();

  const aliases = <String, String>{
    'You have already registered this coupon.': 'You have already registered this coupon.',
    'You have already registered this coupon': 'You have already registered this coupon.',
    'Coupon registered successfully.': 'Coupon registered successfully.',
    'Coupon registered successfully': 'Coupon registered successfully',
    'All coupons have been issued.': 'All coupons have been issued.',
    'All coupons have been issued': 'All coupons have been issued.',
    'This coupon code or name is not valid, not issued yet, or has expired.':
        'This coupon code or name is not valid, not issued yet, or has expired.',
    'This coupon is not valid yet.': 'This coupon is not valid yet.',
    'This coupon is not issued yet. Set Issue status to Issued in the admin panel.':
        'This coupon is not issued yet. Set Issue status to Issued in the admin panel.',
    'This coupon has expired.': 'This coupon has expired.',
    'This coupon has invalid validity dates.': 'This coupon has invalid validity dates.',
    'Failed to register coupon': 'Failed to register coupon',
    'The coupon code is required.': 'The coupon code is required.',
  };

  return aliases[normalized] ?? aliases[message];
}
