import '../../core/network/api_client.dart';
import '../../domain/models/audit_models.dart';

class AuditApiService {
  const AuditApiService({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<List<AuditLogModel>> listAuditLogs({
    String? action,
    int page = 1,
    int limit = 40,
  }) async {
    final res = await _api.get(
      '/audit/logs',
      queryParameters: {
        if (action != null && action.isNotEmpty) 'action': action,
        'page': page,
        'limit': limit,
      },
    );
    final list = res['data'] as List<dynamic>;
    return list
        .cast<Map<String, dynamic>>()
        .map(AuditLogModel.fromJson)
        .toList();
  }

  Future<IntegrityReportModel> verifyIntegrity() async {
    final res = await _api.get('/audit/verify-integrity');
    return IntegrityReportModel.fromJson(res['data'] as Map<String, dynamic>);
  }

  Future<List<AuditNoteModel>> listAuditNotes({bool? isResolved}) async {
    final res = await _api.get(
      '/audit/notes',
      queryParameters: {
        if (isResolved != null) 'isResolved': isResolved ? 'true' : 'false',
      },
    );
    final list = res['data'] as List<dynamic>;
    return list
        .cast<Map<String, dynamic>>()
        .map(AuditNoteModel.fromJson)
        .toList();
  }

  Future<void> createAuditNote({
    required String transactionId,
    required String severity,
    required String note,
  }) async {
    await _api.post(
      '/audit/notes',
      data: {
        'transactionId': transactionId,
        'severity': severity,
        'note': note.trim(),
      },
    );
  }

  Future<void> resolveAuditNote(String noteId) async {
    await _api.patch('/audit/notes/$noteId/resolve');
  }
}
