import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../ui/core/responsive_shell.dart';
import '../../ui/features/auth/view_models/auth_controller.dart';
import '../../ui/features/auth/views/force_change_password_screen.dart';
import '../../ui/features/auth/views/login_screen.dart';
import '../../ui/features/auth/views/security_settings_screen.dart';
import '../../ui/features/auth/views/setup_pin_screen.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final notifier = _RouterRefreshNotifier();
  ref.onDispose(notifier.dispose);
  ref.listen<AuthState>(authControllerProvider, (_, _) => notifier.refresh());

  return GoRouter(
    initialLocation: '/',
    refreshListenable: notifier,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final loc = state.matchedLocation;

      if (auth.status == AuthStatus.initializing) {
        return loc == '/splash' ? null : '/splash';
      }

      if (auth.status == AuthStatus.unauthenticated) {
        return loc == '/login' ? null : '/login';
      }

      final user = auth.user!;
      if (user.mustChangePassword) {
        return loc == '/change-password' ? null : '/change-password';
      }

      if (user.needsInitialPinSetup) {
        return loc == '/setup-pin' ? null : '/setup-pin';
      }

      if (loc == '/splash' ||
          loc == '/login' ||
          loc == '/change-password' ||
          loc == '/setup-pin') {
        return '/';
      }

      // Role guards
      if (loc.startsWith('/manage') && !user.role.canManageUsers) {
        return '/';
      }
      if (loc.startsWith('/audit') && !user.role.canViewAuditLogs) {
        return '/';
      }
      if (loc.startsWith('/periods') && user.role.apiValue == 'ANGGOTA') {
        return '/';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/change-password',
        builder: (context, state) => const ForceChangePasswordScreen(),
      ),
      GoRoute(
        path: '/setup-pin',
        builder: (context, state) => const SetupPinScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => ResponsiveShell(
          location: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const _StagePlaceholder(
              title: 'Ringkasan Kas',
              subtitle: 'Modul Dashboard & Ringkasan Kas Tunai (Tahap 4)',
            ),
          ),
          GoRoute(
            path: '/transactions',
            builder: (context, state) => const _StagePlaceholder(
              title: 'Transaksi Kas',
              subtitle: 'Daftar Detail, Input Kas, Void & Draft Lokal (Tahap 4)',
            ),
          ),
          GoRoute(
            path: '/reports',
            builder: (context, state) => const _StagePlaceholder(
              title: 'Laporan Buku Kas Umum',
              subtitle: 'Rekap Bulanan & Ekspor PDF/CSV (Tahap 4)',
            ),
          ),
          GoRoute(
            path: '/periods',
            builder: (context, state) => const _StagePlaceholder(
              title: 'Periode & Kunci Bulan',
              subtitle: 'Kunci Bulan & Permintaan Buka Kunci (Tahap 4)',
            ),
          ),
          GoRoute(
            path: '/audit',
            builder: (context, state) => const _StagePlaceholder(
              title: 'Audit & Integritas',
              subtitle: 'Audit Log, Verifikasi Hash-Chain & Catatan Pengawas (Tahap 4)',
            ),
          ),
          GoRoute(
            path: '/manage',
            builder: (context, state) => const _StagePlaceholder(
              title: 'Kelola Sistem (Master)',
              subtitle: 'Manajemen Akun User & Kategori Kas (Tahap 4)',
            ),
          ),
          GoRoute(
            path: '/security',
            builder: (context, state) => const SecuritySettingsScreen(),
          ),
        ],
      ),
    ],
  );
});

class _StagePlaceholder extends StatelessWidget {
  const _StagePlaceholder({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(subtitle, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}
