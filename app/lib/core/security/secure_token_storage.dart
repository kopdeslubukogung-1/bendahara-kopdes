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
  StoredTokens? _memoryCache;

  // Single atomic key prevents concurrent WebCrypto key-generation race on Flutter Web.
  static const _keyTokensBundle = 'bk_tokens_v2';
  static const _keyBiometricEnabled = 'bk_biometric_enabled';
  static const _keyOfflineDrafts = 'bk_offline_drafts_v1';
  static const _keySummaryCache = 'bk_summary_cache_v1';

  Future<void> saveTokens(StoredTokens tokens) async {
    _memoryCache = tokens;
    final payload = jsonEncode({
      'accessToken': tokens.accessToken,
      'refreshToken': tokens.refreshToken,
    });
    await _storage.write(key: _keyTokensBundle, value: payload);
  }

  Future<StoredTokens?> readTokens() async {
    if (_memoryCache != null) {
      return _memoryCache;
    }

    try {
      final raw = await _storage.read(key: _keyTokensBundle);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final access = decoded['accessToken'] as String?;
      final refresh = decoded['refreshToken'] as String?;
      if (access == null ||
          access.isEmpty ||
          refresh == null ||
          refresh.isEmpty) {
        return null;
      }
      final tokens = StoredTokens(accessToken: access, refreshToken: refresh);
      _memoryCache = tokens;
      return tokens;
    } catch (_) {
      // Self-heal corrupted storage / WebCrypto DOMException cleanly
      await clearTokens();
      return null;
    }
  }

  Future<void> clearTokens() async {
    _memoryCache = null;
    try {
      await _storage.delete(key: _keyTokensBundle);
    } catch (_) {
      // Ignore storage cleanup error
    }
  }

  Future<bool> isBiometricEnabled() async {
    try {
      final raw = await _storage.read(key: _keyBiometricEnabled);
      return raw == 'true';
    } catch (_) {
      return false;
    }
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    await _storage.write(
      key: _keyBiometricEnabled,
      value: enabled ? 'true' : 'false',
    );
  }

  Future<List<Map<String, dynamic>>> readOfflineDrafts() async {
    try {
      final raw = await _storage.read(key: _keyOfflineDrafts);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> writeOfflineDrafts(List<Map<String, dynamic>> drafts) async {
    await _storage.write(key: _keyOfflineDrafts, value: jsonEncode(drafts));
  }

  Future<Map<String, dynamic>?> readSummaryCache() async {
    try {
      final raw = await _storage.read(key: _keySummaryCache);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> writeSummaryCache(Map<String, dynamic> data) async {
    await _storage.write(key: _keySummaryCache, value: jsonEncode(data));
  }
}
