class AuditLogModel {
  const AuditLogModel({
    required this.id,
    required this.seqNo,
    required this.actorRole,
    required this.actorUsername,
    required this.actorFullName,
    required this.action,
    required this.entityType,
    required this.entityId,
    required this.ipAddress,
    required this.deviceInfo,
    required this.createdAt,
  });

  final String id;
  final int seqNo;
  final String? actorRole;
  final String? actorUsername;
  final String? actorFullName;
  final String action;
  final String entityType;
  final String? entityId;
  final String? ipAddress;
  final String? deviceInfo;
  final String createdAt;

  factory AuditLogModel.fromJson(Map<String, dynamic> json) {
    return AuditLogModel(
      id: json['id'] as String,
      seqNo: (json['seqNo'] as num).toInt(),
      actorRole: json['actorRole'] as String?,
      actorUsername: json['actorUsername'] as String?,
      actorFullName: json['actorFullName'] as String?,
      action: json['action'] as String,
      entityType: json['entityType'] as String,
      entityId: json['entityId'] as String?,
      ipAddress: json['ipAddress'] as String?,
      deviceInfo: json['deviceInfo'] as String?,
      createdAt: json['createdAt'] as String,
    );
  }
}

class ChainCheckModel {
  const ChainCheckModel({
    required this.valid,
    required this.checkedCount,
    required this.firstBrokenSeqNo,
  });

  final bool valid;
  final int checkedCount;
  final int? firstBrokenSeqNo;

  factory ChainCheckModel.fromJson(Map<String, dynamic> json) {
    return ChainCheckModel(
      valid: json['valid'] as bool,
      checkedCount: (json['checkedCount'] as num).toInt(),
      firstBrokenSeqNo: (json['firstBrokenSeqNo'] as num?)?.toInt(),
    );
  }
}

class IntegrityReportModel {
  const IntegrityReportModel({
    required this.checkedAt,
    required this.transactions,
    required this.auditLogs,
  });

  final String checkedAt;
  final ChainCheckModel transactions;
  final ChainCheckModel auditLogs;

  bool get allValid => transactions.valid && auditLogs.valid;

  factory IntegrityReportModel.fromJson(Map<String, dynamic> json) {
    return IntegrityReportModel(
      checkedAt: json['checkedAt'] as String,
      transactions: ChainCheckModel.fromJson(
        json['transactions'] as Map<String, dynamic>,
      ),
      auditLogs: ChainCheckModel.fromJson(
        json['auditLogs'] as Map<String, dynamic>,
      ),
    );
  }
}

class AuditNoteModel {
  const AuditNoteModel({
    required this.id,
    required this.transactionId,
    required this.transactionSeqNo,
    required this.transactionDate,
    required this.transactionDescription,
    required this.transactionAmount,
    required this.authorName,
    required this.severity,
    required this.note,
    required this.isResolved,
    required this.createdAt,
    required this.resolvedAt,
  });

  final String id;
  final String transactionId;
  final int? transactionSeqNo;
  final String? transactionDate;
  final String? transactionDescription;
  final int? transactionAmount;
  final String authorName;
  final String severity; // INFO | WARNING | FLAG
  final String note;
  final bool isResolved;
  final String createdAt;
  final String? resolvedAt;

  factory AuditNoteModel.fromJson(Map<String, dynamic> json) {
    return AuditNoteModel(
      id: json['id'] as String,
      transactionId: json['transactionId'] as String? ?? '',
      transactionSeqNo: (json['transactionSeqNo'] as num?)?.toInt(),
      transactionDate: json['transactionDate'] as String?,
      transactionDescription: json['transactionDescription'] as String?,
      transactionAmount: (json['transactionAmount'] as num?)?.toInt(),
      authorName: json['authorName'] as String? ?? '-',
      severity: json['severity'] as String? ?? 'INFO',
      note: json['note'] as String,
      isResolved: json['isResolved'] as bool? ?? false,
      createdAt: json['createdAt'] as String,
      resolvedAt: json['resolvedAt'] as String?,
    );
  }
}
