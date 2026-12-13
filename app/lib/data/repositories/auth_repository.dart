import '../../core/security/secure_token_storage.dart';
import '../../domain/models/auth_user.dart';
import '../services/auth_api_service.dart';

class AuthRepository {
  const AuthRepository({
    required AuthApiService apiService,
    required SecureTokenStorage tokenStorage,
  })  : _api = apiService,
        _storage = tokenStorage;

  final AuthApiService _api;
  final SecureTokenStorage _storage;

  Future<AuthUser?> restoreSession() async {
    final tokens = await _storage.readTokens();
    if (tokens == null) return null;
    return _api.fetchMe();
  }

  Future<AuthUser> login({
    required String username,
    required String password,
  }) async {
    final result = await _api.login(username: username, password: password);
    await _storage.saveTokens(result.tokens);
    return result.user;
  }

  Future<void> logout() async {
    try {
      await _api.logout();
    } finally {
      await _storage.clearTokens();
    }
  }

  Future<void> logoutAll() async {
    try {
      await _api.logoutAll();
    } finally {
      await _storage.clearTokens();
    }
  }

  Future<void> clearLocalSession() => _storage.clearTokens();

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) {
    return _api.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
  }

  Future<void> setInitialPin({
    required String currentPassword,
    required String pin,
  }) {
    return _api.setInitialPin(currentPassword: currentPassword, pin: pin);
  }

  Future<void> changePin({
    required String currentPin,
    required String newPin,
  }) {
    return _api.changePin(currentPin: currentPin, newPin: newPin);
  }

  Future<List<UserSessionItem>> listSessions() => _api.listSessions();

  Future<void> revokeSession(String sessionId) => _api.revokeSession(sessionId);
}
