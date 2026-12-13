import 'package:bendahara_kopdes/core/utils/formatters.dart';
import 'package:bendahara_kopdes/domain/models/auth_user.dart';
import 'package:bendahara_kopdes/domain/models/ledger_models.dart';
import 'package:bendahara_kopdes/domain/models/user_role.dart';
import 'package:bendahara_kopdes/ui/features/reports/utils/ledger_pdf_builder.dart';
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

  group('Ledger Export & Offline Drafts', () {
    test('round-trips OfflineDraftModel JSON cleanly', () {
      const draft = OfflineDraftModel(
        idempotencyKey: '00000000-0000-4000-8000-000000000001',
        type: TxType.outflow,
        categoryId: 'cat-1',
        categoryName: 'Operasional Kantor & ATK',
        amount: 75000,
        transactionDate: '2026-12-13',
        description: 'Beli tinta printer',
        referenceNo: 'KW-009',
        createdAtIso: '2026-12-13T10:00:00.000Z',
      );
      final restored = OfflineDraftModel.fromJson(draft.toJson());
      expect(restored.idempotencyKey, draft.idempotencyKey);
      expect(restored.amount, 75000);
      expect(restored.type, TxType.outflow);
    });

    test('builds valid CSV and non-empty PDF bytes for monthly ledger', () async {
      const report = LedgerReportModel(
        organization: 'Koperasi Desa Merah Putih Lubuk Ogung',
        reportTitle: 'Buku Kas Umum — Desember 2026',
        generatedAt: '2026-12-13T12:00:00.000Z',
        year: 2026,
        month: 12,
        periodLabel: 'Desember 2026',
        periodStatus: 'OPEN',
        openingBalance: 1000000,
        totalIn: 500000,
        totalOut: 150000,
        closingBalance: 1350000,
        entries: [
          LedgerEntryModel(
            id: 'tx-1',
            seqNo: 1,
            transactionDate: '2026-12-13',
            type: TxType.inflow,
            amount: 500000,
            categoryName: 'Simpanan Wajib',
            description: 'Setoran simpanan wajib Desember',
            referenceNo: 'KW-001',
            status: TxStatus.posted,
            isReversal: false,
            voidReason: null,
            createdByName: 'Bendahara',
            runningBalance: 1500000,
          ),
        ],
        categoryBreakdown: [
          CategoryBreakdownModel(
            categoryName: 'Simpanan Wajib',
            type: TxType.inflow,
            totalAmount: 500000,
            txCount: 1,
          ),
        ],
      );

      final csv = LedgerExportBuilder.buildCsv(report);
      expect(csv, contains('Simpanan Wajib'));
      expect(csv, contains('500000'));

      final pdfBytes = await LedgerExportBuilder.buildPdf(report);
      expect(pdfBytes.length, greaterThan(500));
    });
  });
}
