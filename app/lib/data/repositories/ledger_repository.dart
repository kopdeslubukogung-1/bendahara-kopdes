import '../../core/network/api_exception.dart';
import '../../core/security/secure_token_storage.dart';
import '../../domain/models/ledger_models.dart';
import '../services/ledger_api_service.dart';

class LedgerRepository {
  const LedgerRepository({
    required LedgerApiService apiService,
    required this.storage,
  }) : _api = apiService;

  final LedgerApiService _api;
  final SecureTokenStorage storage;

  String newIdempotencyKey() => _api.newIdempotencyKey();

  /// Loads dashboard summary from server, falling back to encrypted local cache on network failure.
  Future<DashboardSummaryModel> getDashboardSummary() async {
    try {
      final raw = await _api.fetchSummaryRaw();
      await storage.writeSummaryCache(raw);
      return DashboardSummaryModel.fromJson(raw);
    } on ApiException catch (err) {
      if (err.isNetworkError) {
        final cached = await storage.readSummaryCache();
        if (cached != null) {
          return DashboardSummaryModel.fromJson(cached, fromCache: true);
        }
      }
      rethrow;
    }
  }

  Future<List<OfflineDraftModel>> listOfflineDrafts() async {
    final list = await storage.readOfflineDrafts();
    return list.map(OfflineDraftModel.fromJson).toList();
  }

  Future<void> saveOfflineDraft(OfflineDraftModel draft) async {
    final current = await listOfflineDrafts();
    final updated = [
      draft,
      ...current.where((d) => d.idempotencyKey != draft.idempotencyKey),
    ];
    await storage.writeOfflineDrafts(updated.map((e) => e.toJson()).toList());
  }

  Future<void> deleteOfflineDraft(String idempotencyKey) async {
    final current = await listOfflineDrafts();
    final remaining = current
        .where((d) => d.idempotencyKey != idempotencyKey)
        .map((e) => e.toJson())
        .toList();
    await storage.writeOfflineDrafts(remaining);
  }

  Future<void> submitDraft({
    required OfflineDraftModel draft,
    required String pin,
  }) async {
    await _api.createTransaction(
      type: draft.type,
      categoryId: draft.categoryId,
      amount: draft.amount,
      transactionDate: draft.transactionDate,
      description: draft.description,
      referenceNo: draft.referenceNo,
      pin: pin,
      idempotencyKey: draft.idempotencyKey,
    );
    await deleteOfflineDraft(draft.idempotencyKey);
  }
}
