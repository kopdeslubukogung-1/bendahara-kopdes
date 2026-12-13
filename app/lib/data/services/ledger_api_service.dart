import '../../core/network/api_client.dart';
import '../../domain/models/audit_models.dart';
import '../../domain/models/ledger_models.dart';

class PagedTransactions {
  const PagedTransactions({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
  });

  final List<TransactionItemModel> items;
  final int page;
  final int limit;
  final int total;
}

class TransactionDetailModel {
  const TransactionDetailModel({
    required this.transaction,
    required this.recordHash,
    required this.auditNotes,
  });

  final TransactionItemModel transaction;
  final String recordHash;
  final List<AuditNoteModel> auditNotes;
}

class LedgerApiService {
  const LedgerApiService({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  String newIdempotencyKey() => _api.newIdempotencyKey();

  Future<Map<String, dynamic>> fetchSummaryRaw() async {
    final res = await _api.get('/reports/summary');
    return res['data'] as Map<String, dynamic>;
  }

  Future<LedgerReportModel> fetchMonthlyLedger({
    required int year,
    required int month,
  }) async {
    final res = await _api.get(
      '/reports/ledger',
      queryParameters: {'year': year, 'month': month},
    );
    return LedgerReportModel.fromJson(res['data'] as Map<String, dynamic>);
  }

  Future<List<CategoryModel>> fetchCategories({
    TxType? type,
    bool includeInactive = false,
  }) async {
    final res = await _api.get(
      '/categories',
      queryParameters: {
        if (type != null) 'type': type.apiValue,
        'includeInactive': includeInactive ? 'true' : 'false',
      },
    );
    final list = res['data'] as List<dynamic>;
    return list
        .cast<Map<String, dynamic>>()
        .map(CategoryModel.fromJson)
        .toList();
  }

  Future<CategoryModel> createCategory({
    required String name,
    required TxType type,
  }) async {
    final res = await _api.post(
      '/categories',
      data: {'name': name, 'type': type.apiValue},
    );
    return CategoryModel.fromJson(res['data'] as Map<String, dynamic>);
  }

  Future<CategoryModel> updateCategory({
    required String id,
    String? name,
    bool? isActive,
  }) async {
    final res = await _api.patch(
      '/categories/$id',
      data: {
        'name': ?name,
        'isActive': ?isActive,
      },
    );
    return CategoryModel.fromJson(res['data'] as Map<String, dynamic>);
  }

  Future<PagedTransactions> fetchTransactions({
    int? year,
    int? month,
    TxType? type,
    TxStatus? status,
    String? search,
    int page = 1,
    int limit = 30,
  }) async {
    final res = await _api.get(
      '/transactions',
      queryParameters: {
        'year': ?year,
        'month': ?month,
        if (type != null) 'type': type.apiValue,
        if (status != null) 'status': status.apiValue,
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        'page': page,
        'limit': limit,
      },
    );
    final list = res['data'] as List<dynamic>;
    final meta = res['meta'] as Map<String, dynamic>? ?? const {};
    return PagedTransactions(
      items: list
          .cast<Map<String, dynamic>>()
          .map(TransactionItemModel.fromJson)
          .toList(),
      page: (meta['page'] as num?)?.toInt() ?? page,
      limit: (meta['limit'] as num?)?.toInt() ?? limit,
      total: (meta['total'] as num?)?.toInt() ?? list.length,
    );
  }

  Future<TransactionDetailModel> fetchTransactionDetail(String id) async {
    final res = await _api.get('/transactions/$id');
    final data = res['data'] as Map<String, dynamic>;
    final notesRaw = data['auditNotes'] as List<dynamic>? ?? const [];
    return TransactionDetailModel(
      transaction: TransactionItemModel.fromJson(data),
      recordHash: data['recordHash'] as String? ?? '',
      auditNotes: notesRaw
          .cast<Map<String, dynamic>>()
          .map(AuditNoteModel.fromJson)
          .toList(),
    );
  }

  Future<void> createTransaction({
    required TxType type,
    required String categoryId,
    required int amount,
    required String transactionDate,
    required String description,
    String? referenceNo,
    required String pin,
    required String idempotencyKey,
  }) async {
    await _api.post(
      '/transactions',
      transactionPin: pin,
      idempotencyKey: idempotencyKey,
      data: {
        'type': type.apiValue,
        'categoryId': categoryId,
        'amount': amount,
        'transactionDate': transactionDate,
        'description': description,
        if (referenceNo != null && referenceNo.trim().isNotEmpty)
          'referenceNo': referenceNo.trim(),
      },
    );
  }

  Future<void> voidTransaction({
    required String id,
    required String reason,
    required String pin,
    required String idempotencyKey,
  }) async {
    await _api.post(
      '/transactions/$id/void',
      transactionPin: pin,
      idempotencyKey: idempotencyKey,
      data: {'reason': reason},
    );
  }
}
