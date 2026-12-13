import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/services/auth_api_service.dart';
import '../network/api_client.dart';
import '../security/biometric_service.dart';
import '../security/secure_token_storage.dart';

final secureTokenStorageProvider = Provider<SecureTokenStorage>((ref) {
  return SecureTokenStorage();
});

final biometricServiceProvider = Provider<BiometricService>((ref) {
  return BiometricService();
});

final sessionExpiredSignalProvider =
    NotifierProvider<SessionExpiredSignal, int>(SessionExpiredSignal.new);

class SessionExpiredSignal extends Notifier<int> {
  @override
  int build() => 0;

  void notifyExpired() {
    state = state + 1;
  }
}

final apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.watch(secureTokenStorageProvider);
  return ApiClient(
    tokenStorage: storage,
    onSessionExpired: () async {
      await storage.clearTokens();
      ref.read(sessionExpiredSignalProvider.notifier).notifyExpired();
    },
  );
});

final authApiServiceProvider = Provider<AuthApiService>((ref) {
  return AuthApiService(apiClient: ref.watch(apiClientProvider));
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    apiService: ref.watch(authApiServiceProvider),
    tokenStorage: ref.watch(secureTokenStorageProvider),
  );
});
