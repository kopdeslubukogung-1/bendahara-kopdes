import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/di/providers.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../domain/models/auth_user.dart';

enum AuthStatus {
  initializing,
  unauthenticated,
  authenticated,
}

class AuthState {
  const AuthState({
    required this.status,
    this.user,
    this.isLocked = false,
    this.errorMessage,
  });

  final AuthStatus status;
  final AuthUser? user;
  final bool isLocked;
  final String? errorMessage;

  AuthState copyWith({
    AuthStatus? status,
    AuthUser? user,
    bool clearUser = false,
    bool? isLocked,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      isLocked: isLocked ?? this.isLocked,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    ref.listen<int>(sessionExpiredSignalProvider, (prev, next) {
      if (prev != null && next > prev) {
        state = const AuthState(
          status: AuthStatus.unauthenticated,
          errorMessage: 'Sesi Anda telah berakhir atau dicabut. Silakan login kembali.',
        );
      }
    });

    Future.microtask(restoreSession);
    return const AuthState(status: AuthStatus.initializing);
  }

  Future<void> restoreSession() async {
    final repo = ref.read(authRepositoryProvider);
    try {
      final user = await repo.restoreSession();
      if (user == null) {
        state = const AuthState(status: AuthStatus.unauthenticated);
      } else {
        state = AuthState(status: AuthStatus.authenticated, user: user);
      }
    } on ApiException catch (err) {
      if (!err.isNetworkError) {
        await repo.clearLocalSession();
      }
      state = AuthState(
        status: AuthStatus.unauthenticated,
        errorMessage: err.isNetworkError ? err.message : null,
      );
    } catch (_) {
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }

  Future<void> login({
    required String username,
    required String password,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    final user = await repo.login(username: username, password: password);
    state = AuthState(status: AuthStatus.authenticated, user: user);
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    await repo.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    final currentUser = state.user;
    if (currentUser != null) {
      state = state.copyWith(
        user: currentUser.copyWith(mustChangePassword: false),
      );
    }
  }

  Future<void> setInitialPin({
    required String currentPassword,
    required String pin,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    await repo.setInitialPin(currentPassword: currentPassword, pin: pin);
    final currentUser = state.user;
    if (currentUser != null) {
      state = state.copyWith(user: currentUser.copyWith(hasPin: true));
    }
  }

  Future<void> changePin({
    required String currentPin,
    required String newPin,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    await repo.changePin(currentPin: currentPin, newPin: newPin);
  }

  void lockApp() {
    if (state.status == AuthStatus.authenticated && !state.isLocked) {
      state = state.copyWith(isLocked: true);
    }
  }

  void unlockApp() {
    if (state.isLocked) {
      state = state.copyWith(isLocked: false);
    }
  }

  Future<void> logout() async {
    final repo = ref.read(authRepositoryProvider);
    await repo.logout();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  Future<void> logoutAll() async {
    final repo = ref.read(authRepositoryProvider);
    await repo.logoutAll();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}
