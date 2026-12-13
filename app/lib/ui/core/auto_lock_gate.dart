import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/config/app_config.dart';
import '../../core/di/providers.dart';
import '../../core/theme/app_theme.dart';
import '../features/auth/view_models/auth_controller.dart';
import 'secure_screen_wrapper.dart';

class AutoLockGate extends ConsumerStatefulWidget {
  const AutoLockGate({
    required this.child,
    super.key,
  });

  final Widget child;

  @override
  ConsumerState<AutoLockGate> createState() => _AutoLockGateState();
}

class _AutoLockGateState extends ConsumerState<AutoLockGate>
    with WidgetsBindingObserver {
  Timer? _idleTimer;
  DateTime? _pausedAt;
  bool _unlocking = false;
  String? _unlockError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _resetIdleTimer();
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final auth = ref.read(authControllerProvider);
    if (auth.status != AuthStatus.authenticated) return;

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _pausedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final paused = _pausedAt;
      _pausedAt = null;
      if (paused != null &&
          DateTime.now().difference(paused) >= AppConfig.backgroundLockTimeout) {
        ref.read(authControllerProvider.notifier).lockApp();
      }
      _resetIdleTimer();
    }
  }

  void _resetIdleTimer() {
    _idleTimer?.cancel();
    _idleTimer = Timer(AppConfig.idleLockTimeout, () {
      if (!mounted) return;
      final auth = ref.read(authControllerProvider);
      if (auth.status == AuthStatus.authenticated && !auth.isLocked) {
        ref.read(authControllerProvider.notifier).lockApp();
      }
    });
  }

  Future<void> _unlockWithBiometric() async {
    setState(() {
      _unlocking = true;
      _unlockError = null;
    });
    try {
      final biometric = ref.read(biometricServiceProvider);
      final supported = await biometric.isSupported();
      if (!supported) {
        setState(() {
          _unlockError =
              'Biometrik tidak tersedia di perangkat ini. Silakan login ulang untuk melanjutkan.';
        });
        return;
      }

      final ok = await biometric.authenticate(
        reason: 'Verifikasi identitas untuk membuka kembali Bendahara Kopdes',
      );
      if (ok && mounted) {
        ref.read(authControllerProvider.notifier).unlockApp();
        _resetIdleTimer();
      } else if (mounted) {
        setState(() => _unlockError = 'Verifikasi dibatalkan atau gagal.');
      }
    } finally {
      if (mounted) {
        setState(() => _unlocking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final showLockOverlay =
        auth.status == AuthStatus.authenticated && auth.isLocked;

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _resetIdleTimer(),
      child: Stack(
        children: [
          widget.child,
          if (showLockOverlay)
            Positioned.fill(
              child: SecureScreenWrapper(
                child: Material(
                  color: AppTheme.neutralSurface,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 400),
                      child: Card(
                        margin: const EdgeInsets.all(24),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.shield_outlined,
                                size: 48,
                                color: AppTheme.primaryRed,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Aplikasi Terkunci Otomatis',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Sesi ${auth.user?.fullName ?? ""} dikunci demi keamanan karena tidak aktif.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                              if (_unlockError != null) ...[
                                const SizedBox(height: 12),
                                Text(
                                  _unlockError!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppTheme.expenseRed,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 20),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  onPressed:
                                      _unlocking ? null : _unlockWithBiometric,
                                  icon: const Icon(Icons.fingerprint),
                                  label: Text(
                                    _unlocking
                                        ? 'Memverifikasi...'
                                        : 'Buka dengan Biometrik / Kunci HP',
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton(
                                  onPressed: () {
                                    ref
                                        .read(authControllerProvider.notifier)
                                        .logout();
                                  },
                                  child: const Text('Keluar & Login Ulang'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
