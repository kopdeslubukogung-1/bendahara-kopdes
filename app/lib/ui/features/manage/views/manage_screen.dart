import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/di/feature_providers.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../domain/models/ledger_models.dart';
import '../../../../domain/models/managed_user_model.dart';
import '../../../../domain/models/user_role.dart';
import '../../../core/pin_input_dialog.dart';
import '../../../core/secure_screen_wrapper.dart';

class ManageScreen extends ConsumerStatefulWidget {
  const ManageScreen({super.key});

  @override
  ConsumerState<ManageScreen> createState() => _ManageScreenState();
}

class _ManageScreenState extends ConsumerState<ManageScreen> {
  List<ManagedUserModel> _users = [];
  List<CategoryModel> _categories = [];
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
      final results = await Future.wait([
        ref.read(usersApiServiceProvider).listUsers(),
        ref.read(ledgerApiServiceProvider).fetchCategories(includeInactive: true),
      ]);
      if (!mounted) return;
      setState(() {
        _users = results[0] as List<ManagedUserModel>;
        _categories = results[1] as List<CategoryModel>;
      });
    } on ApiException catch (err) {
      if (mounted) setState(() => _error = err.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createUser() async {
    final usernameCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    UserRole role = UserRole.anggota;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (c, setLocal) => AlertDialog(
          title: const Text('Tambah Akun User'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: usernameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Username (huruf kecil, tanpa spasi)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Lengkap'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<UserRole>(
                  initialValue: role,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: UserRole.values
                      .map((r) => DropdownMenuItem(value: r, child: Text(r.label)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setLocal(() => role = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password Sementara (min. 8 huruf+angka)',
                  ),
                ),
              ],
            ),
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
    final username = usernameCtrl.text.trim();
    final fullName = nameCtrl.text.trim();
    final pass = passCtrl.text;
    usernameCtrl.dispose();
    nameCtrl.dispose();
    passCtrl.dispose();
    if (ok != true || !mounted) return;

    final pin = await showTransactionPinDialog(
      context,
      title: 'Konfirmasi Master',
      description: 'Buat akun @$username sebagai ${role.label}?',
      confirmLabel: 'Buat Akun',
    );
    if (pin == null || !mounted) return;

    try {
      await ref.read(usersApiServiceProvider).createUser(
            username: username,
            fullName: fullName,
            role: role,
            temporaryPassword: pass,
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

  Future<void> _userAction(ManagedUserModel u, String action) async {
    if (action == 'toggle_active') {
      final pin = await showTransactionPinDialog(
        context,
        title: u.isActive ? 'Nonaktifkan Akun' : 'Aktifkan Akun',
        description:
            '${u.isActive ? "Nonaktifkan" : "Aktifkan kembali"} akun @${u.username}?',
      );
      if (pin == null || !mounted) return;
      try {
        await ref.read(usersApiServiceProvider).updateUser(
              userId: u.id,
              isActive: !u.isActive,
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
    } else if (action == 'reset_password') {
      final ctrl = TextEditingController();
      final tempPass = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Reset Password @${u.username}'),
          content: TextField(
            controller: ctrl,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Password Sementara Baru (min. 8 huruf+angka)',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(ctrl.text),
              child: const Text('Lanjut PIN'),
            ),
          ],
        ),
      );
      ctrl.dispose();
      if (tempPass == null || tempPass.isEmpty || !mounted) return;
      final pin = await showTransactionPinDialog(
        context,
        title: 'Konfirmasi Reset Password',
        description: 'Reset password @${u.username} dan cabut semua sesinya?',
      );
      if (pin == null || !mounted) return;
      try {
        await ref.read(usersApiServiceProvider).resetPassword(
              userId: u.id,
              temporaryPassword: tempPass,
              pin: pin,
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Password berhasil direset.')),
          );
        }
      } on ApiException catch (err) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(err.message)),
          );
        }
      }
    } else if (action == 'reset_pin') {
      final pin = await showTransactionPinDialog(
        context,
        title: 'Konfirmasi Reset PIN',
        description: 'Hapus PIN Transaksi @${u.username} agar mengatur ulang?',
      );
      if (pin == null || !mounted) return;
      try {
        await ref.read(usersApiServiceProvider).resetPin(userId: u.id, pin: pin);
        await _load();
      } on ApiException catch (err) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(err.message)),
          );
        }
      }
    } else if (action == 'revoke_sessions') {
      final pin = await showTransactionPinDialog(
        context,
        title: 'Paksa Keluar Semua Perangkat',
        description: 'Cabut seluruh sesi aktif milik @${u.username}?',
      );
      if (pin == null || !mounted) return;
      try {
        await ref
            .read(usersApiServiceProvider)
            .revokeSessions(userId: u.id, pin: pin);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Seluruh sesi user telah dicabut.')),
          );
        }
      } on ApiException catch (err) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(err.message)),
          );
        }
      }
    }
  }

  Future<void> _createCategory() async {
    final nameCtrl = TextEditingController();
    TxType type = TxType.outflow;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (c, setLocal) => AlertDialog(
          title: const Text('Tambah Kategori Kas'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<TxType>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Jenis'),
                items: const [
                  DropdownMenuItem(value: TxType.inflow, child: Text('Kas Masuk')),
                  DropdownMenuItem(value: TxType.outflow, child: Text('Pengeluaran')),
                ],
                onChanged: (v) {
                  if (v != null) setLocal(() => type = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Nama Kategori'),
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
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    final name = nameCtrl.text.trim();
    nameCtrl.dispose();
    if (ok != true || name.length < 2 || !mounted) return;
    try {
      await ref
          .read(ledgerApiServiceProvider)
          .createCategory(name: name, type: type);
      await _load();
    } on ApiException catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err.message)),
        );
      }
    }
  }

  Future<void> _toggleCategory(CategoryModel cat) async {
    try {
      await ref
          .read(ledgerApiServiceProvider)
          .updateCategory(id: cat.id, isActive: !cat.isActive);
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
    return SecureScreenWrapper(
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Kelola Sistem (Master)'),
            bottom: const TabBar(
              tabs: [
                Tab(text: 'Akun User'),
                Tab(text: 'Kategori Kas'),
              ],
            ),
            actions: [
              IconButton(
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(child: Text(_error!))
                  : TabBarView(
                      children: [
                        _buildUsersTab(),
                        _buildCategoriesTab(),
                      ],
                    ),
        ),
      ),
    );
  }

  Widget _buildUsersTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: _createUser,
            icon: const Icon(Icons.person_add),
            label: const Text('Tambah Akun'),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              for (var i = 0; i < _users.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: _users[i].isActive
                        ? AppTheme.primaryRed
                        : AppTheme.textSecondary,
                    foregroundColor: Colors.white,
                    child: Text(_users[i].username[0].toUpperCase()),
                  ),
                  title: Text(
                    _users[i].fullName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '@${_users[i].username} · ${_users[i].role.label} · ${_users[i].isActive ? "Aktif" : "Nonaktif"}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (act) => _userAction(_users[i], act),
                    itemBuilder: (ctx) => [
                      PopupMenuItem(
                        value: 'toggle_active',
                        child: Text(
                          _users[i].isActive ? 'Nonaktifkan' : 'Aktifkan',
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'reset_password',
                        child: Text('Reset Password'),
                      ),
                      if (_users[i].role.requiresPin)
                        const PopupMenuItem(
                          value: 'reset_pin',
                          child: Text('Reset PIN Transaksi'),
                        ),
                      const PopupMenuItem(
                        value: 'revoke_sessions',
                        child: Text('Paksa Keluar Sesi'),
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

  Widget _buildCategoriesTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: _createCategory,
            icon: const Icon(Icons.add),
            label: const Text('Tambah Kategori'),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              for (var i = 0; i < _categories.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                SwitchListTile(
                  title: Text(_categories[i].name),
                  subtitle: Text(_categories[i].type.label),
                  value: _categories[i].isActive,
                  onChanged: (_) => _toggleCategory(_categories[i]),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
