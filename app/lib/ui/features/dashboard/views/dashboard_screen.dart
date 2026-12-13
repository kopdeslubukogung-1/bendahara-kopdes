import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/di/feature_providers.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../domain/models/ledger_models.dart';
import '../../auth/view_models/auth_controller.dart';
import '../../transactions/views/transaction_form_dialog.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  DashboardSummaryModel? _summary;
  List<TransactionItemModel> _recentTx = [];
  int _draftCount = 0;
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
      final ledgerRepo = ref.read(ledgerRepositoryProvider);
      final ledgerApi = ref.read(ledgerApiServiceProvider);

      final summary = await ledgerRepo.getDashboardSummary();
      final drafts = await ledgerRepo.listOfflineDrafts();

      List<TransactionItemModel> recent = [];
      if (!summary.fromCache) {
        final paged = await ledgerApi.fetchTransactions(page: 1, limit: 6);
        recent = paged.items;
      }

      if (!mounted) return;
      setState(() {
        _summary = summary;
        _recentTx = recent;
        _draftCount = drafts.length;
      });
    } on ApiException catch (err) {
      if (mounted) setState(() => _error = err.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openNewTransaction(TxType initialType) async {
    final changed = await showTransactionFormDialog(
      context,
      ref,
      initialType: initialType,
    );
    if (changed == true) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(AppConfig.appName, style: TextStyle(fontSize: 17)),
            Text(
              AppConfig.organizationName,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading && _summary == null
            ? const Center(child: CircularProgressIndicator())
            : _error != null && _summary == null
                ? ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.wifi_off,
                                size: 40,
                                color: AppTheme.expenseRed,
                              ),
                              const SizedBox(height: 12),
                              Text(_error!, textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: _load,
                                child: const Text('Coba Lagi'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  )
                : _buildContent(user?.role.canRecordTransactions ?? false),
      ),
    );
  }

  Widget _buildContent(bool isBendahara) {
    final s = _summary!;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (s.fromCache)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.accentGold.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppTheme.accentGold.withValues(alpha: 0.4),
              ),
            ),
            child: const Row(
              children: [
                Icon(Icons.cloud_off, color: AppTheme.accentGold, size: 18),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Sinyal sedang lemah. Menampilkan saldo terakhir dari cache terenkripsi.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        _BalanceHeroCard(summary: s),
        const SizedBox(height: 14),
        if (isBendahara) ...[
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.incomeGreen,
                  ),
                  onPressed: () => _openNewTransaction(TxType.inflow),
                  icon: const Icon(Icons.arrow_downward_rounded),
                  label: const Text('Kas Masuk'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _openNewTransaction(TxType.outflow),
                  icon: const Icon(Icons.arrow_upward_rounded),
                  label: const Text('Pengeluaran'),
                ),
              ),
            ],
          ),
          if (_draftCount > 0) ...[
            const SizedBox(height: 10),
            Card(
              color: AppTheme.accentGold.withValues(alpha: 0.1),
              child: ListTile(
                leading: const Icon(
                  Icons.drafts_outlined,
                  color: AppTheme.accentGold,
                ),
                title: Text(
                  '$_draftCount Draft Lokal Belum Terkirim',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                subtitle: const Text(
                  'Ketuk untuk kirim ke server saat sinyal stabil.',
                  style: TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go('/transactions'),
              ),
            ),
          ],
          const SizedBox(height: 14),
        ],
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: 'Masuk (${s.periodLabel})',
                value: Formatters.rupiah(s.totalIn),
                color: AppTheme.incomeGreen,
                icon: Icons.trending_up,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MetricCard(
                label: 'Keluar (${s.periodLabel})',
                value: Formatters.rupiah(s.totalOut),
                color: AppTheme.expenseRed,
                icon: Icons.trending_down,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: 'Transaksi Sah',
                value: '${s.postedCount} transaksi',
                color: AppTheme.textPrimary,
                icon: Icons.check_circle_outline,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MetricCard(
                label: 'Dibatalkan (Void)',
                value: '${s.voidedCount} transaksi',
                color: AppTheme.textSecondary,
                icon: Icons.cancel_outlined,
              ),
            ),
          ],
        ),
        if (s.pendingUnlockRequests > 0 || s.unresolvedAuditNotes > 0) ...[
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                if (s.pendingUnlockRequests > 0)
                  ListTile(
                    leading: const Icon(
                      Icons.lock_open_outlined,
                      color: AppTheme.accentGold,
                    ),
                    title: Text(
                      '${s.pendingUnlockRequests} permintaan buka kunci bulan menunggu',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go('/periods'),
                  ),
                if (s.unresolvedAuditNotes > 0)
                  ListTile(
                    leading: const Icon(
                      Icons.flag_outlined,
                      color: AppTheme.primaryRed,
                    ),
                    title: Text(
                      '${s.unresolvedAuditNotes} catatan pemeriksaan Pengawas terbuka',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go('/audit'),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Transaksi Terbaru',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            TextButton(
              onPressed: () => context.go('/transactions'),
              child: const Text('Lihat Semua'),
            ),
          ],
        ),
        if (_recentTx.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'Belum ada transaksi kas tercatat.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.textSecondary),
              ),
            ),
          )
        else
          Card(
            child: Column(
              children: [
                for (var i = 0; i < _recentTx.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _RecentTxTile(item: _recentTx[i]),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _BalanceHeroCard extends StatelessWidget {
  const _BalanceHeroCard({required this.summary});

  final DashboardSummaryModel summary;

  @override
  Widget build(BuildContext context) {
    final statusText = switch (summary.periodStatus) {
      'LOCKED' => 'Periode Terkunci',
      'TEMP_UNLOCKED' => 'Terbuka Sementara',
      _ => 'Periode Aktif',
    };

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.primaryRed, AppTheme.primaryRedDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Saldo ${summary.cashAccountName}',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${summary.periodLabel} · $statusText',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            Formatters.rupiah(summary.currentBalance),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Selisih bersih bulan ini: ${Formatters.rupiah(summary.netChange, withSign: true)}',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentTxTile extends StatelessWidget {
  const _RecentTxTile({required this.item});

  final TransactionItemModel item;

  @override
  Widget build(BuildContext context) {
    final isIn = item.type == TxType.inflow;
    final isVoided = item.status == TxStatus.voided;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: (isIn ? AppTheme.incomeGreen : AppTheme.expenseRed)
            .withValues(alpha: 0.12),
        child: Icon(
          isIn ? Icons.arrow_downward : Icons.arrow_upward,
          color: isIn ? AppTheme.incomeGreen : AppTheme.expenseRed,
          size: 18,
        ),
      ),
      title: Text(
        item.description,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14,
          decoration: isVoided ? TextDecoration.lineThrough : null,
        ),
      ),
      subtitle: Text(
        '${Formatters.accountingDate(item.transactionDate)} · ${item.categoryName}${isVoided ? " · DIBATALKAN" : ""}',
        style: const TextStyle(fontSize: 12),
      ),
      trailing: Text(
        '${isIn ? "+" : "-"}${Formatters.rupiah(item.amount)}',
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: isVoided
              ? AppTheme.textSecondary
              : (isIn ? AppTheme.incomeGreen : AppTheme.expenseRed),
          decoration: isVoided ? TextDecoration.lineThrough : null,
        ),
      ),
    );
  }
}
