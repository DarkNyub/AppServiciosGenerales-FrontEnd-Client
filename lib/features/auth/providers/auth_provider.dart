import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_repository.dart';
import 'auth_state.dart';

// Importante: Elimina la clase AuthState de este archivo ya que ahora está importada de auth_state.dart

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    // Al instanciarse este provider (cuando la app abre), disparamos la verificación.
    // Usamos Future.microtask para no bloquear la construcción inicial del estado.
    Future.microtask(() => checkAuthStatus());

    // Estado inicial: verificando (útil para mostrar un Splash Screen de carga)
    return AuthState(status: AuthStatus.checking);
  }

  /// Revisa si hay sesión activa y actualiza el estado global.
  Future<void> checkAuthStatus() async {
    final repository = ref.read(authRepositoryProvider);
    final isTokenValid = await repository.checkAndRefreshToken();

    if (isTokenValid) {
      state = state.copyWith(status: AuthStatus.authenticated);
    } else {
      state = state.copyWith(status: AuthStatus.unauthenticated);
    }
  }

  /// Método de login manual (desde la pantalla de Login)
  Future<bool> login(String email, String password) async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final repository = ref.read(authRepositoryProvider);
      final success = await repository.login(email, password);

      if (success) {
        state = state.copyWith(
          isLoading: false,
          status: AuthStatus.authenticated,
        );
        return true;
      } else {
        state = state.copyWith(
          isLoading: false,
          error: 'Credenciales inválidas',
        );
        return false;
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    }
  }

  /// Método para cerrar sesión manualmente (desde el menú o drawer)
  Future<void> logout() async {
    final repository = ref.read(authRepositoryProvider);
    await repository.logout();

    // Reiniciamos el estado mandando al usuario al login
    state = state.copyWith(
      status: AuthStatus.unauthenticated,
      clearError: true,
    );
  }

  /// Registra un nuevo cliente y actualiza el estado global de sesión autenticada.
  Future<bool> registrarCliente({
    required String nombreCompleto,
    required String email,
    required String password,
    required String telefono,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final repository = ref.read(authRepositoryProvider);
      final success = await repository.registrarCliente(
        nombreCompleto: nombreCompleto,
        email: email,
        password: password,
        telefono: telefono,
      );

      state = state.copyWith(
        isLoading: false,
        status: success ? AuthStatus.authenticated : AuthStatus.unauthenticated,
      );
      return success;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    }
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(() {
  return AuthNotifier();
});
