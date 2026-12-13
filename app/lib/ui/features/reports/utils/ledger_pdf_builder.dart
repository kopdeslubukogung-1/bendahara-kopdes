import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../../core/utils/formatters.dart';
import '../../../../domain/models/ledger_models.dart';

class LedgerExportBuilder {
  const LedgerExportBuilder._();

  static Future<Uint8List> buildPdf(LedgerReportModel report) async {
    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Text(
            report.organization.toUpperCase(),
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            report.reportTitle.replaceAll('—', '-'),
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(
            'Dicetak: ${Formatters.timestampWib(report.generatedAt)} | Status Periode: ${report.periodStatus}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 14),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _summaryBox('Saldo Awal', Formatters.rupiah(report.openingBalance)),
                _summaryBox('Total Kas Masuk', Formatters.rupiah(report.totalIn)),
                _summaryBox('Total Pengeluaran', Formatters.rupiah(report.totalOut)),
                _summaryBox('Saldo Akhir', Formatters.rupiah(report.closingBalance)),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.Text(
            'Rincian Buku Kas Umum',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 8.5,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.red900),
            cellStyle: const pw.TextStyle(fontSize: 8),
            columnWidths: {
              0: const pw.FixedColumnWidth(56),
              1: const pw.FlexColumnWidth(2.4),
              2: const pw.FlexColumnWidth(1.3),
              3: const pw.FixedColumnWidth(68),
              4: const pw.FixedColumnWidth(68),
              5: const pw.FixedColumnWidth(72),
            },
            headers: const [
              'Tanggal',
              'Uraian & Status',
              'Kategori',
              'Masuk',
              'Keluar',
              'Saldo',
            ],
            data: report.entries.map((e) {
              final statusNote = e.status == TxStatus.voided
                  ? ' [BATAL: ${e.voidReason ?? "-"}]'
                  : (e.isReversal ? ' [KOREKSI]' : '');
              return [
                e.transactionDate,
                '${e.description}$statusNote',
                e.categoryName,
                e.type == TxType.inflow ? Formatters.rupiah(e.amount) : '-',
                e.type == TxType.outflow ? Formatters.rupiah(e.amount) : '-',
                Formatters.rupiah(e.runningBalance),
              ];
            }).toList(),
          ),
          if (report.categoryBreakdown.isNotEmpty) ...[
            pw.SizedBox(height: 16),
            pw.Text(
              'Ringkasan per Kategori (Transaksi Sah)',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 8.5,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              headers: const ['Jenis', 'Kategori', 'Jumlah Tx', 'Total'],
              data: report.categoryBreakdown
                  .map(
                    (c) => [
                      c.type.label,
                      c.categoryName,
                      '${c.txCount}',
                      Formatters.rupiah(c.totalAmount),
                    ],
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _summaryBox(String label, String value) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(label, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
        pw.SizedBox(height: 2),
        pw.Text(value, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
      ],
    );
  }

  static String buildCsv(LedgerReportModel report) {
    final buf = StringBuffer();
    buf.writeln(
      'NoUrut,Tanggal,Jenis,Kategori,Uraian,NoKwitansi,Status,NominalMasuk,NominalKeluar,SaldoBerjalan,Pencatat',
    );
    for (final e in report.entries) {
      String esc(String? s) {
        final v = (s ?? '').replaceAll('"', '""');
        return '"$v"';
      }

      buf.writeln([
        e.seqNo,
        e.transactionDate,
        e.type.apiValue,
        esc(e.categoryName),
        esc(e.description),
        esc(e.referenceNo),
        e.status.apiValue,
        e.type == TxType.inflow ? e.amount : 0,
        e.type == TxType.outflow ? e.amount : 0,
        e.runningBalance,
        esc(e.createdByName),
      ].join(','));
    }
    return buf.toString();
  }
}
