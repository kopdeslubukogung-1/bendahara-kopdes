import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/ledger_repository.dart';
import '../../data/services/audit_api_service.dart';
import '../../data/services/ledger_api_service.dart';
import '../../data/services/periods_api_service.dart';
import '../../data/services/users_api_service.dart';
import 'providers.dart';

final ledgerApiServiceProvider = Provider<LedgerApiService>((ref) {
  return LedgerApiService(apiClient: ref.watch(apiClientProvider));
});

final ledgerRepositoryProvider = Provider<LedgerRepository>((ref) {
  return LedgerRepository(
    apiService: ref.watch(ledgerApiServiceProvider),
    storage: ref.watch(secureTokenStorageProvider),
  );
});

final periodsApiServiceProvider = Provider<PeriodsApiService>((ref) {
  return PeriodsApiService(apiClient: ref.watch(apiClientProvider));
});

final auditApiServiceProvider = Provider<AuditApiService>((ref) {
  return AuditApiService(apiClient: ref.watch(apiClientProvider));
});

final usersApiServiceProvider = Provider<UsersApiService>((ref) {
  return UsersApiService(apiClient: ref.watch(apiClientProvider));
});
