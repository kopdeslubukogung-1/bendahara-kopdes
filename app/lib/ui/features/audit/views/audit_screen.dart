import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/di/feature_providers.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../domain/models/audit_models.dart';
import '../../auth/view_models/auth_controller.dart';

class AuditScreen extends ConsumerStatefulWidget {
  const AuditScreen({super.key});

  @override
  ConsumerState<AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends ConsumerState<AuditScreen> {
  List<AuditLogModel> _logs = [];
  List<AuditNoteModel> _notes = [];
  IntegrityReportModel? _integrity;
  bool _loading = true;
  bool _verifying = false;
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
      final api = ref.read(auditApiServiceProvider);
      final results = await Future.wait([
        api.listAuditLogs(limit: 50),
        api.listAuditNotes(),
      ]);
      if (!mounted) return;
      setState(() {
        _logs = results[0] as List<AuditLogModel>;
        _notes = results[1] as List<AuditNoteModel>;
      });
    } on ApiException catch (err) {
      if (mounted) setState(() => _error = err.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyIntegrity() async {
    setState(() => _verifying = true);
    try {
      final report = await ref.read(auditApiServiceProvider).verifyIntegrity();
      if (mounted) {
        setState(() => _integrity = report);
      }
      await _load();
    } on ApiException catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resolveNote(String noteId) async {
    try {
      await ref.read(auditApiServiceProvider).resolveAuditNote(noteId);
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
    final canWriteNotes =
        ref.watch(authControllerProvider).user?.role.canWriteAuditNotes ??
            false;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Audit & Integritas Data'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Integritas & Audit Log'),
              Tab(text: 'Catatan Pengawas'),
            ],
          ),
          actions: [
            IconButton(
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: TabBarView(
          children: [
            _buildLogsAndIntegrityTab(),
            _buildNotesTab(canWriteNotes),
          ],
        ),
      ),
    );
  }

  Widget _buildLogsAndIntegrityTab() {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.verified_user, color: AppTheme.primaryRed),
                      SizedBox(width: 8),
                      Text(
                        'Verifikasi Rantai Hash SHA-256',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Memeriksa keaslian setiap baris transaksi & audit log di Neon PostgreSQL untuk memastikan tidak ada manipulasi data di luar aplikasi.',
                    style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _verifying ? null : _verifyIntegrity,
                    icon: const Icon(Icons.security),
                    label: Text(
                      _verifying
                          ? 'Memeriksa Rantai Hash...'
                          : 'Jalankan Cek Integritas Sekarang',
                    ),
                  ),
                  if (_integrity != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: (_integrity!.allValid
                                ? AppTheme.incomeGreen
                                : AppTheme.expenseRed)
                            .withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _integrity!.allValid
                                ? 'STATUS: 100% VALID (TIDAK ADA MANIPULASI)'
                                : 'PERINGATAN: TERDETEKSI KETIDAKCOCOKAN HASH!',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: _integrity!.allValid
                                  ? AppTheme.incomeGreen
                                  : AppTheme.expenseRed,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Transaksi: ${_integrity!.transactions.checkedCount} baris (${_integrity!.transactions.valid ? "Valid" : "Rusak di #${_integrity!.transactions.firstBrokenSeqNo}"})',
                            style: const TextStyle(fontSize: 12),
                          ),
                          Text(
                            'Audit Log: ${_integrity!.auditLogs.checkedCount} baris (${_integrity!.auditLogs.valid ? "Valid" : "Rusak di #${_integrity!.auditLogs.firstBrokenSeqNo}"})',
                            style: const TextStyle(fontSize: 12),
                          ),
                          Text(
                            'Diperiksa: ${Formatters.timestampWib(_integrity!.checkedAt)}',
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
          ),
          const SizedBox(height: 14),
          const Text(
            'Riwayat Audit Log Terbaru',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: 8),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_error != null)
            Text(_error!, style: const TextStyle(color: AppTheme.expenseRed))
          else
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < _logs.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      dense: true,
                      title: Text(
                        '#${_logs[i].seqNo} · ${_logs[i].action}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      subtitle: Text(
                        '${_logs[i].actorFullName ?? _logs[i].actorUsername ?? "Sistem"} (${_logs[i].actorRole ?? "-"})'
                        ' · ${_logs[i].entityType}'
                        '\n${Formatters.timestampWib(_logs[i].createdAt)} · IP: ${_logs[i].ipAddress ?? "-"}',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNotesTab(bool canWriteNotes) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_notes.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Belum ada catatan pemeriksaan Pengawas. Buka detail transaksi untuk menambahkan catatan.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textSecondary),
                ),
              ),
            )
          else
            for (final note in _notes)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: Icon(
                    note.severity == 'FLAG'
                        ? Icons.flag
                        : (note.severity == 'WARNING'
                            ? Icons.warning_amber
                            : Icons.info_outline),
                    color: note.severity == 'FLAG'
                        ? AppTheme.expenseRed
                        : (note.severity == 'WARNING'
                            ? AppTheme.accentGold
                            : AppTheme.textSecondary),
                  ),
                  title: Text(
                    note.note,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Tx #${note.transactionSeqNo ?? "-"} (${note.transactionDescription ?? "-"})'
                    '\n${note.authorName} · ${Formatters.timestampWib(note.createdAt)} · ${note.isResolved ? "Selesai" : "Terbuka"}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: canWriteNotes && !note.isResolved
                      ? TextButton(
                          onPressed: () => _resolveNote(note.id),
                          child: const Text('Selesai'),
                        )
                      : null,
                ),
              ),
        ],
      ),
    );
  }
}
