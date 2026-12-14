/// Define los tres estados globales posibles de la sesión en la aplicación.
enum AuthStatus {
  checking, // Cuando la app abre y está verificando/refrescando el token
  authenticated, // El token es válido y el usuario está logueado
  unauthenticated, // No hay token, expiró o el usuario cerró sesión
}

/// Clase que encapsula todo el estado de autenticación (Global y de UI).
class AuthState {
  final AuthStatus status;
  final bool isLoading; // Para indicar si se está procesando un login manual
  final String? error; // Para mostrar mensajes de error en la UI

  AuthState({
    this.status = AuthStatus.checking,
    this.isLoading = false,
    this.error,
  });

  /// Método para clonar el estado actualizando solo los valores necesarios.
  /// Se usa [clearError] para poder borrar el error si se pasa a true.
  AuthState copyWith({
    AuthStatus? status,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}
