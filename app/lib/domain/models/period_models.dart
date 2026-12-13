class AccountingPeriodModel {
  const AccountingPeriodModel({
    required this.id,
    required this.year,
    required this.month,
    required this.label,
    required this.status,
    required this.openingBalance,
    required this.closingBalance,
    required this.lockedAt,
    required this.unlockExpiresAt,
  });

  final String id;
  final int year;
  final int month;
  final String label;
  final String status; // OPEN | LOCKED | TEMP_UNLOCKED
  final int openingBalance;
  final int? closingBalance;
  final String? lockedAt;
  final String? unlockExpiresAt;

  bool get isLocked => status == 'LOCKED';
  bool get isTempUnlocked => status == 'TEMP_UNLOCKED';

  factory AccountingPeriodModel.fromJson(Map<String, dynamic> json) {
    return AccountingPeriodModel(
      id: json['id'] as String,
      year: (json['year'] as num).toInt(),
      month: (json['month'] as num).toInt(),
      label: json['label'] as String,
      status: json['status'] as String,
      openingBalance: (json['openingBalance'] as num).toInt(),
      closingBalance: (json['closingBalance'] as num?)?.toInt(),
      lockedAt: json['lockedAt'] as String?,
      unlockExpiresAt: json['unlockExpiresAt'] as String?,
    );
  }
}

class UnlockRequestModel {
  const UnlockRequestModel({
    required this.id,
    required this.year,
    required this.month,
    required this.label,
    required this.requestedByName,
    required this.reason,
    required this.status,
    required this.reviewNote,
    required this.durationHours,
    required this.createdAt,
    required this.reviewedAt,
  });

  final String id;
  final int year;
  final int month;
  final String label;
  final String requestedByName;
  final String reason;
  final String status; // PENDING | APPROVED | REJECTED
  final String? reviewNote;
  final int durationHours;
  final String createdAt;
  final String? reviewedAt;

  factory UnlockRequestModel.fromJson(Map<String, dynamic> json) {
    return UnlockRequestModel(
      id: json['id'] as String,
      year: (json['year'] as num).toInt(),
      month: (json['month'] as num).toInt(),
      label: json['label'] as String,
      requestedByName: json['requestedByName'] as String? ?? '-',
      reason: json['reason'] as String,
      status: json['status'] as String,
      reviewNote: json['reviewNote'] as String?,
      durationHours: (json['durationHours'] as num?)?.toInt() ?? 24,
      createdAt: json['createdAt'] as String,
      reviewedAt: json['reviewedAt'] as String?,
    );
  }
}
