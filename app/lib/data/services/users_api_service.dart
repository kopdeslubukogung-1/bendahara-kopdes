import '../../core/network/api_client.dart';
import '../../domain/models/managed_user_model.dart';
import '../../domain/models/user_role.dart';

class UsersApiService {
  const UsersApiService({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<List<ManagedUserModel>> listUsers({String? search}) async {
    final res = await _api.get(
      '/users',
      queryParameters: {
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        'limit': 100,
      },
    );
    final list = res['data'] as List<dynamic>;
    return list
        .cast<Map<String, dynamic>>()
        .map(ManagedUserModel.fromJson)
        .toList();
  }

  Future<ManagedUserModel> createUser({
    required String username,
    required String fullName,
    required UserRole role,
    required String temporaryPassword,
    required String pin,
  }) async {
    final res = await _api.post(
      '/users',
      transactionPin: pin,
      data: {
        'username': username.trim().toLowerCase(),
        'fullName': fullName.trim(),
        'role': role.apiValue,
        'temporaryPassword': temporaryPassword,
      },
    );
    return ManagedUserModel.fromJson(res['data'] as Map<String, dynamic>);
  }

  Future<ManagedUserModel> updateUser({
    required String userId,
    String? fullName,
    UserRole? role,
    bool? isActive,
    required String pin,
  }) async {
    final res = await _api.patch(
      '/users/$userId',
      transactionPin: pin,
      data: {
        if (fullName != null) 'fullName': fullName.trim(),
        if (role != null) 'role': role.apiValue,
        'isActive': ?isActive,
      },
    );
    return ManagedUserModel.fromJson(res['data'] as Map<String, dynamic>);
  }

  Future<void> resetPassword({
    required String userId,
    required String temporaryPassword,
    required String pin,
  }) async {
    await _api.post(
      '/users/$userId/reset-password',
      transactionPin: pin,
      data: {'temporaryPassword': temporaryPassword},
    );
  }

  Future<void> resetPin({
    required String userId,
    required String pin,
  }) async {
    await _api.post('/users/$userId/reset-pin', transactionPin: pin);
  }

  Future<void> revokeSessions({
    required String userId,
    required String pin,
  }) async {
    await _api.post('/users/$userId/revoke-sessions', transactionPin: pin);
  }
}
