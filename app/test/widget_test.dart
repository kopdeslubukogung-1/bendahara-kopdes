import 'package:bendahara_kopdes/core/utils/formatters.dart';
import 'package:bendahara_kopdes/domain/models/auth_user.dart';
import 'package:bendahara_kopdes/domain/models/user_role.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Formatters', () {
    test('formats Rupiah integers cleanly without decimals', () {
      expect(Formatters.rupiah(150000), contains('150.000'));
      expect(Formatters.rupiah(0), contains('0'));
      expect(Formatters.rupiah(-50000), startsWith('-'));
      expect(Formatters.rupiah(25000, withSign: true), startsWith('+'));
    });

    test('formats accounting date and WIB timestamps accurately', () {
      expect(Formatters.accountingDate('2026-12-13'), '13 Des 2026');
      expect(Formatters.periodLabel(2026, 1), 'Januari 2026');
      // 18:00 UTC -> 01:00 WIB next day
      expect(
        Formatters.timestampWib('2026-12-13T18:00:00.000Z'),
        '14 Des 2026, 01:00 WIB',
      );
    });
  });

  group('UserRole & AuthUser', () {
    test('parses role permissions strictly according to RBAC contract', () {
      expect(UserRole.fromApi('MASTER').canManageUsers, isTrue);
      expect(UserRole.fromApi('MASTER').canRecordTransactions, isFalse);
      expect(UserRole.fromApi('BENDAHARA').canRecordTransactions, isTrue);
      expect(UserRole.fromApi('BENDAHARA').requiresPin, isTrue);
      expect(UserRole.fromApi('PENGAWAS').canViewAuditLogs, isTrue);
      expect(UserRole.fromApi('PENGAWAS').canWriteAuditNotes, isTrue);
      expect(UserRole.fromApi('ANGGOTA').requiresPin, isFalse);
    });

    test('detects when initial PIN setup is required', () {
      final bendaharaNoPin = AuthUser.fromJson({
        'id': 'u1',
        'username': 'bendahara',
        'fullName': 'Siti',
        'role': 'BENDAHARA',
        'mustChangePassword': false,
        'hasPin': false,
      });
      expect(bendaharaNoPin.needsInitialPinSetup, isTrue);

      final anggotaNoPin = AuthUser.fromJson({
        'id': 'u2',
        'username': 'anggota1',
        'fullName': 'Budi',
        'role': 'ANGGOTA',
        'mustChangePassword': false,
        'hasPin': false,
      });
      expect(anggotaNoPin.needsInitialPinSetup, isFalse);
    });
  });
}
