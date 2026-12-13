import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class StoredTokens {
  const StoredTokens({
    required this.accessToken,
    required this.refreshToken,
  });

  final String accessToken;
  final String refreshToken;
}

class SecureTokenStorage {
  SecureTokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(
                resetOnError: true,
                migrateWithBackup: false,
              ),
            );

  final FlutterSecureStorage _storage;

  static const _keyAccessToken = 'bk_access_token';
  static const _keyRefreshToken = 'bk_refresh_token';
  static const _keyBiometricEnabled = 'bk_biometric_enabled';
  static const _keyOfflineDrafts = 'bk_offline_drafts_v1';
  static const _keySummaryCache = 'bk_summary_cache_v1';

  Future<void> saveTokens(StoredTokens tokens) async {
    await Future.wait([
      _storage.write(key: _keyAccessToken, value: tokens.accessToken),
      _storage.write(key: _keyRefreshToken, value: tokens.refreshToken),
    ]);
  }

  Future<StoredTokens?> readTokens() async {
    final access = await _storage.read(key: _keyAccessToken);
    final refresh = await _storage.read(key: _keyRefreshToken);
    if (access == null || access.isEmpty || refresh == null || refresh.isEmpty) {
      return null;
    }
    return StoredTokens(accessToken: access, refreshToken: refresh);
  }

  Future<void> clearTokens() async {
    await Future.wait([
      _storage.delete(key: _keyAccessToken),
      _storage.delete(key: _keyRefreshToken),
    ]);
  }

  Future<bool> isBiometricEnabled() async {
    final raw = await _storage.read(key: _keyBiometricEnabled);
    return raw == 'true';
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    await _storage.write(
      key: _keyBiometricEnabled,
      value: enabled ? 'true' : 'false',
    );
  }

  Future<List<Map<String, dynamic>>> readOfflineDrafts() async {
    final raw = await _storage.read(key: _keyOfflineDrafts);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<void> writeOfflineDrafts(List<Map<String, dynamic>> drafts) async {
    await _storage.write(key: _keyOfflineDrafts, value: jsonEncode(drafts));
  }

  Future<Map<String, dynamic>?> readSummaryCache() async {
    final raw = await _storage.read(key: _keySummaryCache);
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    return decoded is Map<String, dynamic> ? decoded : null;
  }

  Future<void> writeSummaryCache(Map<String, dynamic> data) async {
    await _storage.write(key: _keySummaryCache, value: jsonEncode(data));
  }
}
