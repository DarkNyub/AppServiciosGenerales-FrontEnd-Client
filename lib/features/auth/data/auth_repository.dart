import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';
import '../../../core/storage/secure_storage_provider.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.read(dioProvider), ref.read(tokenStorageProvider));
});

class AuthRepository {
  final Dio _dio;
  final TokenStorage _tokenStorage;

  AuthRepository(this._dio, this._tokenStorage);

  /// Realiza el login manual y guarda el token.
  Future<bool> login(String email, String password) async {
    try {
      final response = await _dio.post(
        '/Autenticacion/login',
        data: {'email': email, 'password': password},
      );

      final token = response.data['token'];
      if (token != null) {
        await _tokenStorage.saveToken(token);
        return true;
      }
      return false;
    } on DioException catch (e) {
      final mensajeError =
          e.response?.data['mensaje'] ?? 'Error de conexión al iniciar sesión';
      throw Exception(mensajeError);
    }
  }

  /// Verifica si existe un token e intenta refrescarlo en el backend.
  /// Retorna TRUE si logró obtener un token fresco, FALSE en caso contrario.
  Future<bool> checkAndRefreshToken() async {
    final hasToken = await _tokenStorage.hasToken();
    if (!hasToken) {
      return false;
    }

    try {
      // Endpoint sugerido en tu backend de .NET para refrescar la sesión
      // Nota: El interceptor de Dio ya inyectará el token viejo en el header Authorization
      final response = await _dio.post('/Autenticacion/refresh-token');

      final newToken = response.data['token'];
      if (newToken != null) {
        // Pisamos el token viejo con el nuevo (fresco por 24 horas más)
        await _tokenStorage.saveToken(newToken);
        return true;
      }
      return false;
    } catch (e) {
      // Si falla (ej. el token anterior estaba totalmente expirado o corrupto)
      // borramos la basura para dejar la app limpia.
      await _tokenStorage.deleteToken();
      return false;
    }
  }

  /// Cierra sesión localmente eliminando el token.
  Future<void> logout() async {
    await _tokenStorage.deleteToken();
  }

  /// Registra un nuevo cliente y autentica su sesión automáticamente
  Future<bool> registrarCliente({
    required String nombreCompleto,
    required String email,
    required String password,
    required String telefono,
    String direccionPrincipal =
        'Por definir', // Valor por defecto para pasar validación de .NET
  }) async {
    try {
      final response = await _dio.post(
        '/Usuarios/registro-cliente',
        data: {
          'nombreCompleto': nombreCompleto,
          'email': email,
          'password': password,
          'telefono': telefono,
          'direccionPrincipal': direccionPrincipal,
        },
      );

      // Si el endpoint ya devuelve el token, lo guardamos directo
      if (response.data is Map && response.data['token'] != null) {
        await _tokenStorage.saveToken(response.data['token']);
        return true;
      }

      // Si solo confirma la creación, iniciamos sesión automáticamente
      return await login(email, password);
    } on DioException catch (e) {
      final mensajeError = e.response?.data is Map
          ? (e.response?.data['mensaje'] ?? 'Error al registrar usuario')
          : 'Error de conexión al registrar';
      throw Exception(mensajeError);
    }
  }
}
