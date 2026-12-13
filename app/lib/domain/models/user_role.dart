enum UserRole {
  master('MASTER', 'Master Admin'),
  bendahara('BENDAHARA', 'Bendahara'),
  pengawas('PENGAWAS', 'Pengawas'),
  anggota('ANGGOTA', 'Anggota');

  const UserRole(this.apiValue, this.label);

  final String apiValue;
  final String label;

  bool get requiresPin => this == UserRole.master || this == UserRole.bendahara;
  bool get canRecordTransactions => this == UserRole.bendahara;
  bool get canManageUsers => this == UserRole.master;
  bool get canViewAuditLogs =>
      this == UserRole.master || this == UserRole.pengawas;
  bool get canWriteAuditNotes => this == UserRole.pengawas;

  static UserRole fromApi(String value) {
    for (final role in UserRole.values) {
      if (role.apiValue == value) return role;
    }
    throw ArgumentError('Role tidak dikenal: $value');
  }
}
