import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';
import '../../../../core/di/feature_providers.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../domain/models/ledger_models.dart';
import '../utils/ledger_pdf_builder.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  int _year = DateTime.now().year;
  int _month = DateTime.now().month;
  LedgerReportModel? _report;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ref
          .read(ledgerApiServiceProvider)
          .fetchMonthlyLedger(year: _year, month: _month);
      if (mounted) setState(() => _report = data);
    } on ApiException catch (err) {
      if (mounted) setState(() => _error = err.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _exportPdf() async {
    final report = _report;
    if (report == null) return;
    await Printing.layoutPdf(
      name: 'BukuKas_${report.year}_${report.month}.pdf',
      onLayout: (_) => LedgerExportBuilder.buildPdf(report),
    );
  }

  Future<void> _copyCsv() async {
    final report = _report;
    if (report == null) return;
    final csv = LedgerExportBuilder.buildCsv(report);
    await Clipboard.setData(ClipboardData(text: csv));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Data CSV Buku Kas disalin ke clipboard (siap tempel ke Excel).'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan Buku Kas Umum'),
        actions: [
          if (_report != null) ...[
            IconButton(
              tooltip: 'Salin CSV (Excel)',
              onPressed: _copyCsv,
              icon: const Icon(Icons.table_view_outlined),
            ),
            IconButton(
              tooltip: 'Cetak / Unduh PDF',
              onPressed: _exportPdf,
              icon: const Icon(Icons.picture_as_pdf_outlined),
            ),
          ],
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    DropdownButton<int>(
                      value: _month,
                      items: [
                        for (var m = 1; m <= 12; m++)
                          DropdownMenuItem(
                            value: m,
                            child: Text(Formatters.monthName(m)),
                          ),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() => _month = v);
                        _load();
                      },
                    ),
                    DropdownButton<int>(
                      value: _year,
                      items: [
                        for (var y = DateTime.now().year - 3;
                            y <= DateTime.now().year + 1;
                            y++)
                          DropdownMenuItem(value: y, child: Text('$y')),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() => _year = v);
                        _load();
                      },
                    ),
                    if (_report != null)
                      FilledButton.icon(
                        onPressed: _exportPdf,
                        icon: const Icon(Icons.print, size: 18),
                        label: const Text('Cetak / PDF'),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_error != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AppTheme.expenseRed),
                  ),
                ),
              )
            else if (_report != null)
              _buildReportBody(_report!),
          ],
        ),
      ),
    );
  }

  Widget _buildReportBody(LedgerReportModel r) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 24,
              runSpacing: 12,
              children: [
                _SumItem('Saldo Awal', Formatters.rupiah(r.openingBalance)),
                _SumItem(
                  'Total Masuk',
                  Formatters.rupiah(r.totalIn),
                  color: AppTheme.incomeGreen,
                ),
                _SumItem(
                  'Total Keluar',
                  Formatters.rupiah(r.totalOut),
                  color: AppTheme.expenseRed,
                ),
                _SumItem(
                  'Saldo Akhir',
                  Formatters.rupiah(r.closingBalance),
                  color: AppTheme.primaryRed,
                ),
              ],
            ),
          ),
        ),
        if (r.categoryBreakdown.isNotEmpty) ...[
          const SizedBox(height: 14),
          const Text(
            'Rekap per Kategori',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: 6),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < r.categoryBreakdown.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    dense: true,
                    title: Text(r.categoryBreakdown[i].categoryName),
                    subtitle: Text(
                      '${r.categoryBreakdown[i].type.label} · ${r.categoryBreakdown[i].txCount} transaksi',
                    ),
                    trailing: Text(
                      Formatters.rupiah(r.categoryBreakdown[i].totalAmount),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: r.categoryBreakdown[i].type == TxType.inflow
                            ? AppTheme.incomeGreen
                            : AppTheme.expenseRed,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        Text(
          'Mutasi ${r.periodLabel} (${r.entries.length} baris)',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        const SizedBox(height: 6),
        if (r.entries.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'Belum ada mutasi pada periode ini.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.textSecondary),
              ),
            ),
          )
        else
          Card(
            child: Column(
              children: [
                for (var i = 0; i < r.entries.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    title: Text(
                      r.entries[i].description,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        decoration: r.entries[i].status == TxStatus.voided
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    subtitle: Text(
                      '${Formatters.accountingDate(r.entries[i].transactionDate)} · ${r.entries[i].categoryName} · ${r.entries[i].createdByName}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${r.entries[i].type == TxType.inflow ? "+" : "-"}${Formatters.rupiah(r.entries[i].amount)}',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: r.entries[i].type == TxType.inflow
                                ? AppTheme.incomeGreen
                                : AppTheme.expenseRed,
                          ),
                        ),
                        Text(
                          'Saldo: ${Formatters.rupiah(r.entries[i].runningBalance)}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _SumItem extends StatelessWidget {
  const _SumItem(this.label, this.value, {this.color = AppTheme.textPrimary});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }
}
