import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../ui/core/responsive_shell.dart';
import '../../ui/features/audit/views/audit_screen.dart';
import '../../ui/features/auth/view_models/auth_controller.dart';
import '../../ui/features/auth/views/force_change_password_screen.dart';
import '../../ui/features/auth/views/login_screen.dart';
import '../../ui/features/auth/views/security_settings_screen.dart';
import '../../ui/features/auth/views/setup_pin_screen.dart';
import '../../ui/features/dashboard/views/dashboard_screen.dart';
import '../../ui/features/manage/views/manage_screen.dart';
import '../../ui/features/periods/views/periods_screen.dart';
import '../../ui/features/reports/views/reports_screen.dart';
import '../../ui/features/transactions/views/transactions_screen.dart';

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
            builder: (context, state) => const DashboardScreen(),
          ),
          GoRoute(
            path: '/transactions',
            builder: (context, state) => const TransactionsScreen(),
          ),
          GoRoute(
            path: '/reports',
            builder: (context, state) => const ReportsScreen(),
          ),
          GoRoute(
            path: '/periods',
            builder: (context, state) => const PeriodsScreen(),
          ),
          GoRoute(
            path: '/audit',
            builder: (context, state) => const AuditScreen(),
          ),
          GoRoute(
            path: '/manage',
            builder: (context, state) => const ManageScreen(),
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
