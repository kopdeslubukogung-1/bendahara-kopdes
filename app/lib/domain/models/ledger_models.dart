enum TxType {
  inflow('IN', 'Kas Masuk'),
  outflow('OUT', 'Pengeluaran');

  const TxType(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static TxType fromApi(String v) =>
      v == 'IN' ? TxType.inflow : TxType.outflow;
}

enum TxStatus {
  posted('POSTED', 'Sah'),
  voided('VOIDED', 'Dibatalkan');

  const TxStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static TxStatus fromApi(String v) =>
      v == 'VOIDED' ? TxStatus.voided : TxStatus.posted;
}

class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.name,
    required this.type,
    required this.isActive,
  });

  final String id;
  final String name;
  final TxType type;
  final bool isActive;

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: json['id'] as String,
      name: json['name'] as String,
      type: TxType.fromApi(json['type'] as String),
      isActive: json['isActive'] as bool? ?? true,
    );
  }
}

class TransactionItemModel {
  const TransactionItemModel({
    required this.id,
    required this.seqNo,
    required this.cashAccountName,
    required this.categoryId,
    required this.categoryName,
    required this.type,
    required this.amount,
    required this.balanceAfter,
    required this.transactionDate,
    required this.periodYear,
    required this.periodMonth,
    required this.description,
    required this.referenceNo,
    required this.status,
    required this.isReversal,
    required this.reversalOfId,
    required this.voidReason,
    required this.voidedAt,
    required this.createdByName,
    required this.createdAt,
  });

  final String id;
  final int seqNo;
  final String cashAccountName;
  final String categoryId;
  final String categoryName;
  final TxType type;
  final int amount;
  final int balanceAfter;
  final String transactionDate;
  final int periodYear;
  final int periodMonth;
  final String description;
  final String? referenceNo;
  final TxStatus status;
  final bool isReversal;
  final String? reversalOfId;
  final String? voidReason;
  final String? voidedAt;
  final String createdByName;
  final String createdAt;

  factory TransactionItemModel.fromJson(Map<String, dynamic> json) {
    return TransactionItemModel(
      id: json['id'] as String,
      seqNo: (json['seqNo'] as num).toInt(),
      cashAccountName: json['cashAccountName'] as String? ?? 'Kas Tunai',
      categoryId: json['categoryId'] as String,
      categoryName: json['categoryName'] as String? ?? '-',
      type: TxType.fromApi(json['type'] as String),
      amount: (json['amount'] as num).toInt(),
      balanceAfter: (json['balanceAfter'] as num).toInt(),
      transactionDate: json['transactionDate'] as String,
      periodYear: (json['periodYear'] as num).toInt(),
      periodMonth: (json['periodMonth'] as num).toInt(),
      description: json['description'] as String,
      referenceNo: json['referenceNo'] as String?,
      status: TxStatus.fromApi(json['status'] as String),
      isReversal: json['isReversal'] as bool? ?? false,
      reversalOfId: json['reversalOfId'] as String?,
      voidReason: json['voidReason'] as String?,
      voidedAt: json['voidedAt'] as String?,
      createdByName: json['createdByName'] as String? ?? '-',
      createdAt: json['createdAt'] as String,
    );
  }
}

class OfflineDraftModel {
  const OfflineDraftModel({
    required this.idempotencyKey,
    required this.type,
    required this.categoryId,
    required this.categoryName,
    required this.amount,
    required this.transactionDate,
    required this.description,
    required this.referenceNo,
    required this.createdAtIso,
  });

  final String idempotencyKey;
  final TxType type;
  final String categoryId;
  final String categoryName;
  final int amount;
  final String transactionDate;
  final String description;
  final String? referenceNo;
  final String createdAtIso;

  Map<String, dynamic> toJson() => {
        'idempotencyKey': idempotencyKey,
        'type': type.apiValue,
        'categoryId': categoryId,
        'categoryName': categoryName,
        'amount': amount,
        'transactionDate': transactionDate,
        'description': description,
        'referenceNo': referenceNo,
        'createdAtIso': createdAtIso,
      };

  factory OfflineDraftModel.fromJson(Map<String, dynamic> json) {
    return OfflineDraftModel(
      idempotencyKey: json['idempotencyKey'] as String,
      type: TxType.fromApi(json['type'] as String),
      categoryId: json['categoryId'] as String,
      categoryName: json['categoryName'] as String? ?? '-',
      amount: (json['amount'] as num).toInt(),
      transactionDate: json['transactionDate'] as String,
      description: json['description'] as String,
      referenceNo: json['referenceNo'] as String?,
      createdAtIso: json['createdAtIso'] as String,
    );
  }
}

class DashboardSummaryModel {
  const DashboardSummaryModel({
    required this.cashAccountName,
    required this.currentBalance,
    required this.periodYear,
    required this.periodMonth,
    required this.periodLabel,
    required this.periodStatus,
    required this.unlockExpiresAt,
    required this.totalIn,
    required this.totalOut,
    required this.netChange,
    required this.postedCount,
    required this.voidedCount,
    required this.pendingUnlockRequests,
    required this.unresolvedAuditNotes,
    this.fromCache = false,
  });

  final String cashAccountName;
  final int currentBalance;
  final int periodYear;
  final int periodMonth;
  final String periodLabel;
  final String periodStatus;
  final String? unlockExpiresAt;
  final int totalIn;
  final int totalOut;
  final int netChange;
  final int postedCount;
  final int voidedCount;
  final int pendingUnlockRequests;
  final int unresolvedAuditNotes;
  final bool fromCache;

  factory DashboardSummaryModel.fromJson(
    Map<String, dynamic> json, {
    bool fromCache = false,
  }) {
    final acc = json['cashAccount'] as Map<String, dynamic>;
    final period = json['currentPeriod'] as Map<String, dynamic>;
    final month = json['monthSummary'] as Map<String, dynamic>;
    final badges = json['badges'] as Map<String, dynamic>;
    return DashboardSummaryModel(
      cashAccountName: acc['name'] as String? ?? 'Kas Tunai',
      currentBalance: (acc['currentBalance'] as num).toInt(),
      periodYear: (period['year'] as num).toInt(),
      periodMonth: (period['month'] as num).toInt(),
      periodLabel: period['label'] as String,
      periodStatus: period['status'] as String,
      unlockExpiresAt: period['unlockExpiresAt'] as String?,
      totalIn: (month['totalIn'] as num).toInt(),
      totalOut: (month['totalOut'] as num).toInt(),
      netChange: (month['netChange'] as num).toInt(),
      postedCount: (month['postedCount'] as num).toInt(),
      voidedCount: (month['voidedCount'] as num).toInt(),
      pendingUnlockRequests: (badges['pendingUnlockRequests'] as num).toInt(),
      unresolvedAuditNotes: (badges['unresolvedAuditNotes'] as num).toInt(),
      fromCache: fromCache,
    );
  }
}

class LedgerEntryModel {
  const LedgerEntryModel({
    required this.id,
    required this.seqNo,
    required this.transactionDate,
    required this.type,
    required this.amount,
    required this.categoryName,
    required this.description,
    required this.referenceNo,
    required this.status,
    required this.isReversal,
    required this.voidReason,
    required this.createdByName,
    required this.runningBalance,
  });

  final String id;
  final int seqNo;
  final String transactionDate;
  final TxType type;
  final int amount;
  final String categoryName;
  final String description;
  final String? referenceNo;
  final TxStatus status;
  final bool isReversal;
  final String? voidReason;
  final String createdByName;
  final int runningBalance;

  factory LedgerEntryModel.fromJson(Map<String, dynamic> json) {
    return LedgerEntryModel(
      id: json['id'] as String,
      seqNo: (json['seqNo'] as num).toInt(),
      transactionDate: json['transactionDate'] as String,
      type: TxType.fromApi(json['type'] as String),
      amount: (json['amount'] as num).toInt(),
      categoryName: json['categoryName'] as String,
      description: json['description'] as String,
      referenceNo: json['referenceNo'] as String?,
      status: TxStatus.fromApi(json['status'] as String),
      isReversal: json['isReversal'] as bool? ?? false,
      voidReason: json['voidReason'] as String?,
      createdByName: json['createdByName'] as String? ?? '-',
      runningBalance: (json['runningBalance'] as num).toInt(),
    );
  }
}

class CategoryBreakdownModel {
  const CategoryBreakdownModel({
    required this.categoryName,
    required this.type,
    required this.totalAmount,
    required this.txCount,
  });

  final String categoryName;
  final TxType type;
  final int totalAmount;
  final int txCount;

  factory CategoryBreakdownModel.fromJson(Map<String, dynamic> json) {
    return CategoryBreakdownModel(
      categoryName: json['categoryName'] as String,
      type: TxType.fromApi(json['type'] as String),
      totalAmount: (json['totalAmount'] as num).toInt(),
      txCount: (json['txCount'] as num).toInt(),
    );
  }
}

class LedgerReportModel {
  const LedgerReportModel({
    required this.organization,
    required this.reportTitle,
    required this.generatedAt,
    required this.year,
    required this.month,
    required this.periodLabel,
    required this.periodStatus,
    required this.openingBalance,
    required this.totalIn,
    required this.totalOut,
    required this.closingBalance,
    required this.entries,
    required this.categoryBreakdown,
  });

  final String organization;
  final String reportTitle;
  final String generatedAt;
  final int year;
  final int month;
  final String periodLabel;
  final String periodStatus;
  final int openingBalance;
  final int totalIn;
  final int totalOut;
  final int closingBalance;
  final List<LedgerEntryModel> entries;
  final List<CategoryBreakdownModel> categoryBreakdown;

  factory LedgerReportModel.fromJson(Map<String, dynamic> json) {
    final period = json['period'] as Map<String, dynamic>;
    final rawEntries = json['entries'] as List<dynamic>;
    final rawBreakdown = json['categoryBreakdown'] as List<dynamic>;
    return LedgerReportModel(
      organization: json['organization'] as String,
      reportTitle: json['reportTitle'] as String,
      generatedAt: json['generatedAt'] as String,
      year: (period['year'] as num).toInt(),
      month: (period['month'] as num).toInt(),
      periodLabel: period['label'] as String,
      periodStatus: period['status'] as String,
      openingBalance: (json['openingBalance'] as num).toInt(),
      totalIn: (json['totalIn'] as num).toInt(),
      totalOut: (json['totalOut'] as num).toInt(),
      closingBalance: (json['closingBalance'] as num).toInt(),
      entries: rawEntries
          .cast<Map<String, dynamic>>()
          .map(LedgerEntryModel.fromJson)
          .toList(),
      categoryBreakdown: rawBreakdown
          .cast<Map<String, dynamic>>()
          .map(CategoryBreakdownModel.fromJson)
          .toList(),
    );
  }
}
