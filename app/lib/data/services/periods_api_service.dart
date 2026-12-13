import '../../core/network/api_client.dart';
import '../../domain/models/period_models.dart';

class PeriodsApiService {
  const PeriodsApiService({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<List<AccountingPeriodModel>> listPeriods({int? year}) async {
    final res = await _api.get(
      '/periods',
      queryParameters: {'year': ?year},
    );
    final list = res['data'] as List<dynamic>;
    return list
        .cast<Map<String, dynamic>>()
        .map(AccountingPeriodModel.fromJson)
        .toList();
  }

  Future<void> lockPeriod({
    required int year,
    required int month,
    required String pin,
  }) async {
    await _api.post('/periods/$year/$month/lock', transactionPin: pin);
  }

  Future<void> requestUnlock({
    required int year,
    required int month,
    required String reason,
    required String pin,
  }) async {
    await _api.post(
      '/periods/$year/$month/unlock-requests',
      transactionPin: pin,
      data: {'reason': reason},
    );
  }

  Future<List<UnlockRequestModel>> listUnlockRequests({String? status}) async {
    final res = await _api.get(
      '/periods/unlock-requests',
      queryParameters: {'status': ?status},
    );
    final list = res['data'] as List<dynamic>;
    return list
        .cast<Map<String, dynamic>>()
        .map(UnlockRequestModel.fromJson)
        .toList();
  }

  Future<void> approveUnlockRequest({
    required String requestId,
    required int durationHours,
    String? reviewNote,
    required String pin,
  }) async {
    await _api.post(
      '/periods/unlock-requests/$requestId/approve',
      transactionPin: pin,
      data: {
        'durationHours': durationHours,
        if (reviewNote != null && reviewNote.trim().isNotEmpty)
          'reviewNote': reviewNote.trim(),
      },
    );
  }

  Future<void> rejectUnlockRequest({
    required String requestId,
    required String reviewNote,
    required String pin,
  }) async {
    await _api.post(
      '/periods/unlock-requests/$requestId/reject',
      transactionPin: pin,
      data: {'reviewNote': reviewNote.trim()},
    );
  }
}
