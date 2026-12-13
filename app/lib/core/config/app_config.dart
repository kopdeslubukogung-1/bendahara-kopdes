import 'package:flutter/foundation.dart';

class AppConfig {
  const AppConfig._();

  static const String appName = 'Bendahara Kopdes';
  static const String organizationName =
      'Koperasi Desa Merah Putih Lubuk Ogung';

  /// Same-origin `/api/v1` on Flutter Web (Pola B), HTTPS production URL on Android.
  static String get apiBaseUrl {
    const defined = String.fromEnvironment('API_BASE_URL', defaultValue: '');
    if (defined.isNotEmpty) {
      return defined;
    }
    if (kIsWeb) {
      return '/api/v1';
    }
    return 'https://bendahara-kopdes.vercel.app/api/v1';
  }

  static String get platformHeader => kIsWeb ? 'web' : 'android';

  static const Duration idleLockTimeout = Duration(minutes: 5);
  static const Duration backgroundLockTimeout = Duration(minutes: 2);
}
