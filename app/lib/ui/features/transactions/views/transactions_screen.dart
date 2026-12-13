import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/di/feature_providers.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../domain/models/ledger_models.dart';
import '../../../core/pin_input_dialog.dart';
import '../../auth/view_models/auth_controller.dart';
import 'transaction_detail_sheet.dart';
import 'transaction_form_dialog.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final _searchCtrl = TextEditingController();
  TxType? _filterType;
  int? _filterMonth;
  int _filterYear = DateTime.now().year;

  List<TransactionItemModel> _items = [];
  List<OfflineDraftModel> _drafts = [];
  int _total = 0;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(ledgerApiServiceProvider);
      final repo = ref.read(ledgerRepositoryProvider);
      final paged = await api.fetchTransactions(
        year: _filterMonth != null ? _filterYear : null,
        month: _filterMonth,
        type: _filterType,
        search: _searchCtrl.text,
        page: 1,
        limit: 50,
      );
      final drafts = await repo.listOfflineDrafts();
      if (!mounted) return;
      setState(() {
        _items = paged.items;
        _total = paged.total;
        _drafts = drafts;
      });
    } on ApiException catch (err) {
      final drafts = await ref.read(ledgerRepositoryProvider).listOfflineDrafts();
      if (mounted) {
        setState(() {
          _error = err.message;
          _drafts = drafts;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _syncDraft(OfflineDraftModel draft) async {
    final pin = await showTransactionPinDialog(
      context,
      title: 'Kirim Draft Lokal',
      description:
          'Kirim ${draft.type.label} ${Formatters.rupiah(draft.amount)} (${draft.description}) ke server?',
      confirmLabel: 'Kirim Sekarang',
    );
    if (pin == null || !mounted) return;
    try {
      await ref.read(ledgerRepositoryProvider).submitDraft(draft: draft, pin: pin);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Draft berhasil terkirim ke server.')),
        );
        await _load();
      }
    } on ApiException catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err.message)),
        );
      }
    }
  }

  Future<void> _deleteDraft(OfflineDraftModel draft) async {
    await ref
        .read(ledgerRepositoryProvider)
        .deleteOfflineDraft(draft.idempotencyKey);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final isBendahara =
        ref.watch(authControllerProvider).user?.role.canRecordTransactions ??
            false;

    return Scaffold(
      appBar: AppBar(
        title: Text('Transaksi Kas ($_total)'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: isBendahara
          ? FloatingActionButton.extended(
              backgroundColor: AppTheme.primaryRed,
              foregroundColor: Colors.white,
              onPressed: () async {
                final changed = await showTransactionFormDialog(context, ref);
                if (changed == true) await _load();
              },
              icon: const Icon(Icons.add),
              label: const Text('Catat Kas'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildFilterBar(),
            const SizedBox(height: 12),
            if (isBendahara && _drafts.isNotEmpty) ...[
              Text(
                'Draft Lokal Terenkripsi (${_drafts.length})',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppTheme.accentGold,
                ),
              ),
              const SizedBox(height: 6),
              for (final d in _drafts)
                Card(
                  color: AppTheme.accentGold.withValues(alpha: 0.08),
                  child: ListTile(
                    title: Text(d.description),
                    subtitle: Text(
                      '${d.type.label} · ${Formatters.rupiah(d.amount)} · ${Formatters.accountingDate(d.transactionDate)}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Hapus draft',
                          onPressed: () => _deleteDraft(d),
                          icon: const Icon(Icons.delete_outline, size: 20),
                        ),
                        FilledButton(
                          onPressed: () => _syncDraft(d),
                          child: const Text('Kirim'),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 14),
            ],
            if (_error != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AppTheme.expenseRed),
                  ),
                ),
              )
            else if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_items.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Tidak ada transaksi yang cocok dengan filter.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                ),
              )
            else
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < _items.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _TransactionListRow(
                        item: _items[i],
                        onTap: () async {
                          final changed = await showTransactionDetailSheet(
                            context,
                            transactionId: _items[i].id,
                          );
                          if (changed == true) await _load();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 72),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterBar() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 240,
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Cari uraian / no. kwitansi...',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  isDense: true,
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.arrow_forward, size: 18),
                    onPressed: _load,
                  ),
                ),
                onSubmitted: (_) => _load(),
              ),
            ),
            DropdownButton<TxType?>(
              value: _filterType,
              hint: const Text('Semua Jenis'),
              items: const [
                DropdownMenuItem(value: null, child: Text('Semua Jenis')),
                DropdownMenuItem(value: TxType.inflow, child: Text('Kas Masuk')),
                DropdownMenuItem(
                  value: TxType.outflow,
                  child: Text('Pengeluaran'),
                ),
              ],
              onChanged: (v) {
                setState(() => _filterType = v);
                _load();
              },
            ),
            DropdownButton<int?>(
              value: _filterMonth,
              hint: const Text('Semua Bulan'),
              items: [
                const DropdownMenuItem(value: null, child: Text('Semua Bulan')),
                for (var m = 1; m <= 12; m++)
                  DropdownMenuItem(
                    value: m,
                    child: Text('${Formatters.monthName(m)} $_filterYear'),
                  ),
              ],
              onChanged: (v) {
                setState(() => _filterMonth = v);
                _load();
              },
            ),
            if (_filterMonth != null)
              DropdownButton<int>(
                value: _filterYear,
                items: [
                  for (var y = DateTime.now().year - 2;
                      y <= DateTime.now().year + 1;
                      y++)
                    DropdownMenuItem(value: y, child: Text('$y')),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _filterYear = v);
                  _load();
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _TransactionListRow extends StatelessWidget {
  const _TransactionListRow({required this.item, required this.onTap});

  final TransactionItemModel item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isIn = item.type == TxType.inflow;
    final isVoided = item.status == TxStatus.voided;

    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: (isIn ? AppTheme.incomeGreen : AppTheme.expenseRed)
            .withValues(alpha: 0.12),
        child: Icon(
          item.isReversal
              ? Icons.undo
              : (isIn ? Icons.arrow_downward : Icons.arrow_upward),
          color: isIn ? AppTheme.incomeGreen : AppTheme.expenseRed,
          size: 18,
        ),
      ),
      title: Text(
        item.description,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14,
          decoration: isVoided ? TextDecoration.lineThrough : null,
        ),
      ),
      subtitle: Text(
        '${Formatters.accountingDate(item.transactionDate)} · ${item.categoryName}'
        '${item.referenceNo != null ? " · ${item.referenceNo}" : ""}'
        '${isVoided ? " · DIBATALKAN" : ""}',
        style: const TextStyle(fontSize: 12),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            '${isIn ? "+" : "-"}${Formatters.rupiah(item.amount)}',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: isVoided
                  ? AppTheme.textSecondary
                  : (isIn ? AppTheme.incomeGreen : AppTheme.expenseRed),
              decoration: isVoided ? TextDecoration.lineThrough : null,
            ),
          ),
          Text(
            'Saldo: ${Formatters.rupiah(item.balanceAfter)}',
            style: const TextStyle(
              fontSize: 11,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
