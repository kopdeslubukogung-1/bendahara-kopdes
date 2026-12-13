import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/di/providers.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../domain/models/auth_user.dart';
import '../../../core/apk_download_banner.dart';
import '../../../core/secure_screen_wrapper.dart';
import '../view_models/auth_controller.dart';

class SecuritySettingsScreen extends ConsumerStatefulWidget {
  const SecuritySettingsScreen({super.key});

  @override
  ConsumerState<SecuritySettingsScreen> createState() =>
      _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState
    extends ConsumerState<SecuritySettingsScreen> {
  List<UserSessionItem> _sessions = [];
  bool _loadingSessions = true;
  bool _biometricSupported = false;
  bool _biometricEnabled = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loadingSessions = true);
    try {
      final repo = ref.read(authRepositoryProvider);
      final bio = ref.read(biometricServiceProvider);
      final storage = ref.read(secureTokenStorageProvider);

      final results = await Future.wait([
        repo.listSessions(),
        bio.isSupported(),
        storage.isBiometricEnabled(),
      ]);
      if (!mounted) return;
      setState(() {
        _sessions = results[0] as List<UserSessionItem>;
        _biometricSupported = results[1] as bool;
        _biometricEnabled = results[2] as bool;
        _statusMessage = null;
      });
    } on ApiException catch (err) {
      if (mounted) setState(() => _statusMessage = err.message);
    } finally {
      if (mounted) setState(() => _loadingSessions = false);
    }
  }

  Future<void> _showChangePasswordDialog() async {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    String? errText;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setLocalState) => AlertDialog(
          title: const Text('Ganti Password'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (errText != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    errText!,
                    style: const TextStyle(color: AppTheme.expenseRed, fontSize: 13),
                  ),
                ),
              TextField(
                controller: currentCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password Saat Ini'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: newCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password Baru (min. 8 huruf+angka)',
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
              onPressed: () async {
                try {
                  await ref.read(authControllerProvider.notifier).changePassword(
                        currentPassword: currentCtrl.text,
                        newPassword: newCtrl.text,
                      );
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Password berhasil diganti. Semua sesi perangkat lain telah dicabut.',
                        ),
                      ),
                    );
                    _loadData();
                  }
                } on ApiException catch (err) {
                  setLocalState(() => errText = err.message);
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    currentCtrl.dispose();
    newCtrl.dispose();
  }

  Future<void> _showChangePinDialog() async {
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    String? errText;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setLocalState) => AlertDialog(
          title: const Text('Ubah PIN Transaksi'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (errText != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    errText!,
                    style: const TextStyle(color: AppTheme.expenseRed, fontSize: 13),
                  ),
                ),
              TextField(
                controller: oldCtrl,
                obscureText: true,
                maxLength: 6,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'PIN Lama (6 digit)',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: newCtrl,
                obscureText: true,
                maxLength: 6,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'PIN Baru (6 digit)',
                  counterText: '',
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
              onPressed: () async {
                try {
                  await ref.read(authControllerProvider.notifier).changePin(
                        currentPin: oldCtrl.text.trim(),
                        newPin: newCtrl.text.trim(),
                      );
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('PIN Transaksi berhasil diperbarui.')),
                    );
                  }
                } on ApiException catch (err) {
                  setLocalState(() => errText = err.message);
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    oldCtrl.dispose();
    newCtrl.dispose();
  }

  Future<void> _revokeSession(String sessionId) async {
    try {
      await ref.read(authRepositoryProvider).revokeSession(sessionId);
      await _loadData();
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
    final user = ref.watch(authControllerProvider).user;

    return SecureScreenWrapper(
      child: Scaffold(
        appBar: AppBar(title: const Text('Keamanan & Sesi')),
        body: RefreshIndicator(
          onRefresh: _loadData,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (user != null)
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppTheme.primaryRed,
                      foregroundColor: Colors.white,
                      child: Text(user.fullName.isNotEmpty ? user.fullName[0].toUpperCase() : '?'),
                    ),
                    title: Text(
                      user.fullName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('@${user.username} · ${user.role.label}'),
                  ),
                ),
              const SizedBox(height: 12),
              const ApkDownloadCard(),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.password),
                      title: const Text('Ganti Password Akun'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _showChangePasswordDialog,
                    ),
                    if (user?.role.requiresPin == true) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.pin_outlined),
                        title: const Text('Ubah PIN Transaksi (6 Digit)'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _showChangePinDialog,
                      ),
                    ],
                    if (_biometricSupported) ...[
                      const Divider(height: 1),
                      SwitchListTile(
                        secondary: const Icon(Icons.fingerprint),
                        title: const Text('Buka Kunci Otomatis dengan Biometrik'),
                        value: _biometricEnabled,
                        onChanged: (val) async {
                          await ref
                              .read(secureTokenStorageProvider)
                              .setBiometricEnabled(val);
                          if (mounted) setState(() => _biometricEnabled = val);
                        },
                      ),
                    ],
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.lock_clock_outlined),
                      title: const Text('Kunci Aplikasi Sekarang'),
                      onTap: () =>
                          ref.read(authControllerProvider.notifier).lockApp(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Perangkat / Sesi Aktif',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 8),
              if (_statusMessage != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    _statusMessage!,
                    style: const TextStyle(color: AppTheme.expenseRed),
                  ),
                ),
              if (_loadingSessions)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                )
              else
                Card(
                  child: Column(
                    children: [
                      for (var i = 0; i < _sessions.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        ListTile(
                          leading: Icon(
                            _sessions[i].platform == 'android'
                                ? Icons.smartphone
                                : Icons.computer,
                          ),
                          title: Text(
                            '${_sessions[i].deviceName ?? _sessions[i].platform ?? "Perangkat"}${_sessions[i].isCurrent ? " (Perangkat Ini)" : ""}',
                          ),
                          subtitle: Text(
                            'IP: ${_sessions[i].ipAddress ?? "-"} · Terakhir: ${Formatters.timestampWib(_sessions[i].lastUsedAt)}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: _sessions[i].isCurrent
                              ? const Chip(label: Text('Aktif'))
                              : TextButton(
                                  onPressed: () => _revokeSession(_sessions[i].id),
                                  child: const Text('Cabut'),
                                ),
                        ),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: () =>
                    ref.read(authControllerProvider.notifier).logout(),
                icon: const Icon(Icons.logout),
                label: const Text('Keluar dari Perangkat Ini'),
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: AppTheme.expenseRed),
                onPressed: () =>
                    ref.read(authControllerProvider.notifier).logoutAll(),
                icon: const Icon(Icons.devices_other),
                label: const Text('Keluar dari Semua Perangkat'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
