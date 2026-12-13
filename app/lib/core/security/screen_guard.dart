import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class ScreenGuard {
  const ScreenGuard._();

  static const MethodChannel _channel = MethodChannel(
    'id.kopdeslubukogung.bendahara_kopdes/screen_guard',
  );

  /// Enables/disables Android FLAG_SECURE on sensitive screens.
  /// Safe no-op on Web and during widget tests.
  static Future<void> setSecure(bool enabled) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>('setSecure', {'enabled': enabled});
    } on MissingPluginException {
      // No-op in unit/widget tests or unsupported platforms
    } catch (_) {
      // Never crash UI flow because of window flag call
    }
  }
}
