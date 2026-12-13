import '../../core/network/api_client.dart';
import '../../core/security/secure_token_storage.dart';
import '../../domain/models/auth_user.dart';

class LoginResult {
  const LoginResult({
    required this.tokens,
    required this.user,
  });

  final StoredTokens tokens;
  final AuthUser user;
}

class AuthApiService {
  const AuthApiService({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<LoginResult> login({
    required String username,
    required String password,
  }) async {
    final res = await _api.post(
      '/auth/login',
      data: {'username': username.trim().toLowerCase(), 'password': password},
      skipAuth: true,
    );
    final data = res['data'] as Map<String, dynamic>;
    return LoginResult(
      tokens: StoredTokens(
        accessToken: data['accessToken'] as String,
        refreshToken: data['refreshToken'] as String,
      ),
      user: AuthUser.fromJson(data['user'] as Map<String, dynamic>),
    );
  }

  Future<AuthUser> fetchMe() async {
    final res = await _api.get('/auth/me');
    return AuthUser.fromJson(res['data'] as Map<String, dynamic>);
  }

  Future<void> logout() async {
    await _api.post('/auth/logout');
  }

  Future<void> logoutAll() async {
    await _api.post('/auth/logout-all');
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _api.post(
      '/auth/change-password',
      data: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
    );
  }

  Future<void> setInitialPin({
    required String currentPassword,
    required String pin,
  }) async {
    await _api.post(
      '/auth/pin',
      data: {'currentPassword': currentPassword, 'pin': pin},
    );
  }

  Future<void> changePin({
    required String currentPin,
    required String newPin,
  }) async {
    await _api.post(
      '/auth/pin',
      data: {'currentPin': currentPin, 'newPin': newPin},
    );
  }

  Future<List<UserSessionItem>> listSessions() async {
    final res = await _api.get('/auth/sessions');
    final list = res['data'] as List<dynamic>;
    return list
        .cast<Map<String, dynamic>>()
        .map(UserSessionItem.fromJson)
        .toList();
  }

  Future<void> revokeSession(String sessionId) async {
    await _api.delete('/auth/sessions/$sessionId');
  }
}
