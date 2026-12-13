import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/di/feature_providers.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/services/ledger_api_service.dart';
import '../../../../domain/models/ledger_models.dart';
import '../../../core/pin_input_dialog.dart';
import '../../auth/view_models/auth_controller.dart';

Future<bool?> showTransactionDetailSheet(
  BuildContext context, {
  required String transactionId,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _TransactionDetailSheet(transactionId: transactionId),
  );
}

class _TransactionDetailSheet extends ConsumerStatefulWidget {
  const _TransactionDetailSheet({required this.transactionId});

  final String transactionId;

  @override
  ConsumerState<_TransactionDetailSheet> createState() =>
      _TransactionDetailSheetState();
}

class _TransactionDetailSheetState
    extends ConsumerState<_TransactionDetailSheet> {
  TransactionDetailModel? _detail;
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
          .fetchTransactionDetail(widget.transactionId);
      if (mounted) setState(() => _detail = data);
    } on ApiException catch (err) {
      if (mounted) setState(() => _error = err.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _voidTransaction() async {
    final reasonCtrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan / Koreksi Transaksi (Void)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Transaksi asli tidak dihapus. Sistem akan menandainya DIBATALKAN dan membuat jurnal balik saldo otomatis.',
              style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Alasan Pembatalan (wajib min. 5 karakter)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (reasonCtrl.text.trim().length < 5) return;
              Navigator.of(ctx).pop(reasonCtrl.text.trim());
            },
            child: const Text('Lanjut PIN'),
          ),
        ],
      ),
    );
    reasonCtrl.dispose();
    if (reason == null || !mounted) return;

    final pin = await showTransactionPinDialog(
      context,
      title: 'Konfirmasi Pembatalan (Void)',
      description: 'Alasan: $reason',
      confirmLabel: 'Batalkan Transaksi',
    );
    if (pin == null || !mounted) return;

    try {
      final api = ref.read(ledgerApiServiceProvider);
      await api.voidTransaction(
        id: widget.transactionId,
        reason: reason,
        pin: pin,
        idempotencyKey: api.newIdempotencyKey(),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err.message)),
        );
      }
    }
  }

  Future<void> _addAuditNote() async {
    final noteCtrl = TextEditingController();
    String severity = 'INFO';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (c, setLocal) => AlertDialog(
          title: const Text('Tambah Catatan Pengawas'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: severity,
                decoration: const InputDecoration(labelText: 'Tingkat'),
                items: const [
                  DropdownMenuItem(value: 'INFO', child: Text('INFO — Catatan')),
                  DropdownMenuItem(
                    value: 'WARNING',
                    child: Text('WARNING — Perlu Klarifikasi'),
                  ),
                  DropdownMenuItem(
                    value: 'FLAG',
                    child: Text('FLAG — Temuan Penting'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setLocal(() => severity = v);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Isi Catatan Pemeriksaan',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(c).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (noteCtrl.text.trim().length < 3) return;
                Navigator.of(c).pop(true);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await ref.read(auditApiServiceProvider).createAuditNote(
              transactionId: widget.transactionId,
              severity: severity,
              note: noteCtrl.text.trim(),
            );
        await _load();
      } on ApiException catch (err) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(err.message)),
          );
        }
      }
    }
    noteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: _loading
          ? const SizedBox(
              height: 220,
              child: Center(child: CircularProgressIndicator()),
            )
          : _error != null || _detail == null
              ? Text(_error ?? 'Gagal memuat detail.')
              : SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Transaksi #${_detail!.transaction.seqNo}',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Chip(
                            label: Text(_detail!.transaction.status.label),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _InfoRow('Jenis', _detail!.transaction.type.label),
                      _InfoRow(
                        'Nominal',
                        Formatters.rupiah(_detail!.transaction.amount),
                      ),
                      _InfoRow(
                        'Saldo Setelahnya',
                        Formatters.rupiah(_detail!.transaction.balanceAfter),
                      ),
                      _InfoRow(
                        'Tanggal',
                        Formatters.accountingDate(
                          _detail!.transaction.transactionDate,
                        ),
                      ),
                      _InfoRow('Kategori', _detail!.transaction.categoryName),
                      _InfoRow('Uraian', _detail!.transaction.description),
                      _InfoRow(
                        'No. Kwitansi',
                        _detail!.transaction.referenceNo ?? '-',
                      ),
                      _InfoRow(
                        'Dicatat Oleh',
                        '${_detail!.transaction.createdByName} (${Formatters.timestampWib(_detail!.transaction.createdAt)})',
                      ),
                      if (_detail!.transaction.voidReason != null)
                        _InfoRow(
                          'Alasan Void',
                          _detail!.transaction.voidReason!,
                        ),
                      _InfoRow(
                        'Hash SHA-256',
                        _detail!.recordHash.length > 16
                            ? '${_detail!.recordHash.substring(0, 16)}...'
                            : _detail!.recordHash,
                      ),
                      if (_detail!.auditNotes.isNotEmpty) ...[
                        const Divider(height: 24),
                        const Text(
                          'Catatan Pemeriksaan Pengawas',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        for (final note in _detail!.auditNotes)
                          Card(
                            child: ListTile(
                              title: Text(note.note),
                              subtitle: Text(
                                '${note.severity} · ${note.authorName} · ${note.isResolved ? "Selesai" : "Terbuka"}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                      ],
                      const SizedBox(height: 16),
                      if (user?.role.canRecordTransactions == true &&
                          _detail!.transaction.status == TxStatus.posted &&
                          !_detail!.transaction.isReversal)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.expenseRed,
                          ),
                          onPressed: _voidTransaction,
                          icon: const Icon(Icons.cancel_outlined),
                          label: const Text('Batalkan / Koreksi (Void)'),
                        ),
                      if (user?.role.canWriteAuditNotes == true) ...[
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          onPressed: _addAuditNote,
                          icon: const Icon(Icons.flag_outlined),
                          label: const Text('Tambah Catatan Pengawas'),
                        ),
                      ],
                    ],
                  ),
                ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
