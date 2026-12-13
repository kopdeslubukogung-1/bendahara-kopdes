import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/di/feature_providers.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../domain/models/period_models.dart';
import '../../../../domain/models/user_role.dart';
import '../../../core/pin_input_dialog.dart';
import '../../auth/view_models/auth_controller.dart';

class PeriodsScreen extends ConsumerStatefulWidget {
  const PeriodsScreen({super.key});

  @override
  ConsumerState<PeriodsScreen> createState() => _PeriodsScreenState();
}

class _PeriodsScreenState extends ConsumerState<PeriodsScreen> {
  List<AccountingPeriodModel> _periods = [];
  List<UnlockRequestModel> _requests = [];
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
      final api = ref.read(periodsApiServiceProvider);
      final results = await Future.wait([
        api.listPeriods(),
        api.listUnlockRequests(),
      ]);
      if (!mounted) return;
      setState(() {
        _periods = results[0] as List<AccountingPeriodModel>;
        _requests = results[1] as List<UnlockRequestModel>;
      });
    } on ApiException catch (err) {
      if (mounted) setState(() => _error = err.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _lockPeriod(AccountingPeriodModel p) async {
    final pin = await showTransactionPinDialog(
      context,
      title: 'Kunci Buku ${p.label}',
      description:
          'Setelah dikunci, transaksi di ${p.label} tidak bisa ditambah atau dibatalkan tanpa persetujuan Master.',
      confirmLabel: 'Kunci Bulan',
    );
    if (pin == null || !mounted) return;
    try {
      await ref
          .read(periodsApiServiceProvider)
          .lockPeriod(year: p.year, month: p.month, pin: pin);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Periode ${p.label} berhasil dikunci.')),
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

  Future<void> _requestUnlock(AccountingPeriodModel p) async {
    final reasonCtrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Ajukan Buka Kunci ${p.label}'),
        content: TextField(
          controller: reasonCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Alasan perlu koreksi di bulan terkunci (min. 5 karakter)',
          ),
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
      title: 'Konfirmasi Pengajuan',
      description: 'Ajukan pembukaan kunci ${p.label} ke Master?',
      confirmLabel: 'Kirim Pengajuan',
    );
    if (pin == null || !mounted) return;

    try {
      await ref.read(periodsApiServiceProvider).requestUnlock(
            year: p.year,
            month: p.month,
            reason: reason,
            pin: pin,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Permintaan buka kunci berhasil dikirim ke Master.'),
          ),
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

  Future<void> _approveRequest(UnlockRequestModel req) async {
    final noteCtrl = TextEditingController();
    int hours = 24;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (c, setLocal) => AlertDialog(
          title: Text('Setujui Buka Kunci ${req.label}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Alasan Bendahara: ${req.reason}',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: hours,
                decoration: const InputDecoration(labelText: 'Durasi Terbuka'),
                items: const [
                  DropdownMenuItem(value: 6, child: Text('6 Jam')),
                  DropdownMenuItem(value: 24, child: Text('24 Jam (Disarankan)')),
                  DropdownMenuItem(value: 48, child: Text('48 Jam')),
                  DropdownMenuItem(value: 72, child: Text('72 Jam')),
                ],
                onChanged: (v) {
                  if (v != null) setLocal(() => hours = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Catatan Master (Opsional)',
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
              onPressed: () => Navigator.of(c).pop(true),
              child: const Text('Lanjut PIN'),
            ),
          ],
        ),
      ),
    );
    final note = noteCtrl.text.trim();
    noteCtrl.dispose();
    if (confirmed != true || !mounted) return;

    final pin = await showTransactionPinDialog(
      context,
      title: 'Konfirmasi Master',
      description: 'Buka sementara periode ${req.label} selama $hours jam?',
      confirmLabel: 'Setujui',
    );
    if (pin == null || !mounted) return;

    try {
      await ref.read(periodsApiServiceProvider).approveUnlockRequest(
            requestId: req.id,
            durationHours: hours,
            reviewNote: note,
            pin: pin,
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

  Future<void> _rejectRequest(UnlockRequestModel req) async {
    final noteCtrl = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Tolak Permintaan ${req.label}'),
        content: TextField(
          controller: noteCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Alasan Penolakan (wajib min. 3 karakter)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (noteCtrl.text.trim().length < 3) return;
              Navigator.of(ctx).pop(noteCtrl.text.trim());
            },
            child: const Text('Lanjut PIN'),
          ),
        ],
      ),
    );
    noteCtrl.dispose();
    if (note == null || !mounted) return;

    final pin = await showTransactionPinDialog(
      context,
      title: 'Konfirmasi Penolakan',
      description: 'Tolak permintaan buka kunci ${req.label}?',
      confirmLabel: 'Tolak',
    );
    if (pin == null || !mounted) return;

    try {
      await ref.read(periodsApiServiceProvider).rejectUnlockRequest(
            requestId: req.id,
            reviewNote: note,
            pin: pin,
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

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(authControllerProvider).user?.role;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Periode & Kunci Bulan'),
        actions: [
          IconButton(
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!))
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const Text(
                        'Daftar Periode Pembukuan',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_periods.isEmpty)
                        const Card(
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: Text('Belum ada periode pembukuan.'),
                          ),
                        )
                      else
                        Card(
                          child: Column(
                            children: [
                              for (var i = 0; i < _periods.length; i++) ...[
                                if (i > 0) const Divider(height: 1),
                                _buildPeriodTile(_periods[i], role),
                              ],
                            ],
                          ),
                        ),
                      const SizedBox(height: 20),
                      const Text(
                        'Permintaan Buka Kunci Bulan',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_requests.isEmpty)
                        const Card(
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: Text(
                              'Belum ada permintaan buka kunci bulan.',
                              style: TextStyle(color: AppTheme.textSecondary),
                            ),
                          ),
                        )
                      else
                        for (final req in _requests)
                          Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        req.label,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                        ),
                                      ),
                                      Chip(label: Text(req.status)),
                                    ],
                                  ),
                                  Text(
                                    'Diajukan oleh ${req.requestedByName} · ${Formatters.timestampWib(req.createdAt)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text('Alasan: ${req.reason}'),
                                  if (req.reviewNote != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        'Catatan Master: ${req.reviewNote}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ),
                                  if (role == UserRole.master &&
                                      req.status == 'PENDING') ...[
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        FilledButton(
                                          onPressed: () => _approveRequest(req),
                                          child: const Text('Setujui'),
                                        ),
                                        const SizedBox(width: 8),
                                        OutlinedButton(
                                          onPressed: () => _rejectRequest(req),
                                          child: const Text('Tolak'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                    ],
                  ),
      ),
    );
  }

  Widget _buildPeriodTile(AccountingPeriodModel p, UserRole? role) {
    final statusColor = p.isLocked
        ? AppTheme.primaryRed
        : (p.isTempUnlocked ? AppTheme.accentGold : AppTheme.incomeGreen);
    final statusLabel = p.isLocked
        ? 'TERKUNCI'
        : (p.isTempUnlocked ? 'TERBUKA SEMENTARA' : 'TERBUKA');

    return ListTile(
      leading: Icon(
        p.isLocked ? Icons.lock : Icons.lock_open,
        color: statusColor,
      ),
      title: Text(
        p.label,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '$statusLabel'
        '${p.closingBalance != null ? " · Saldo Tutup: ${Formatters.rupiah(p.closingBalance!)}" : ""}'
        '${p.unlockExpiresAt != null ? "\nBerakhir: ${Formatters.timestampWib(p.unlockExpiresAt!)}" : ""}',
        style: const TextStyle(fontSize: 12),
      ),
      trailing: role == UserRole.bendahara
          ? (p.isLocked
              ? OutlinedButton(
                  onPressed: () => _requestUnlock(p),
                  child: const Text('Ajukan Buka'),
                )
              : FilledButton(
                  onPressed: () => _lockPeriod(p),
                  child: const Text('Kunci'),
                ))
          : null,
    );
  }
}
