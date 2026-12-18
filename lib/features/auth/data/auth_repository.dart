import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';
import '../../../core/storage/secure_storage_provider.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.read(dioProvider), ref.read(tokenStorageProvider));
});

/// Repositorio de autenticación y gestión de sesión/dispositivo FCM para App Cliente.
///
/// Contexto: App Cliente - Login, registro, renovación JWT y ciclo de vida del token FCM.
/// Reglas UI/Negocio: Desactiva el token FCM en servidor antes de borrar el JWT local al cerrar sesión.
class AuthRepository {
  final Dio _dio;
  final TokenStorage _tokenStorage;
  String? _ultimoTokenFcm;

  AuthRepository(this._dio, this._tokenStorage);

  String _plataformaActual() {
    if (kIsWeb) return 'WEB';
    return defaultTargetPlatform == TargetPlatform.iOS ? 'IOS' : 'ANDROID';
  }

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
        if (_ultimoTokenFcm != null) {
          await registrarDispositivoFcm(_ultimoTokenFcm!);
        }
        return true;
      }
      return false;
    } on DioException catch (e) {
      final mensajeError = e.response?.data is Map
          ? (e.response?.data['mensaje'] ??
                e.response?.data['Mensaje'] ??
                'Error de conexión al iniciar sesión')
          : 'Error de conexión al iniciar sesión';
      throw Exception(mensajeError);
    }
  }

  /// Verifica si existe un token e intenta refrescarlo en el backend.
  Future<bool> checkAndRefreshToken() async {
    final hasToken = await _tokenStorage.hasToken();
    if (!hasToken) {
      return false;
    }

    try {
      final response = await _dio.post('/Autenticacion/refresh-token');

      final newToken = response.data['token'];
      if (newToken != null) {
        await _tokenStorage.saveToken(newToken);
        if (_ultimoTokenFcm != null) {
          await registrarDispositivoFcm(_ultimoTokenFcm!);
        }
        return true;
      }
      return false;
    } catch (_) {
      await _tokenStorage.deleteToken();
      return false;
    }
  }

  /// Registra o refresca el token FCM del dispositivo contra el Backend sin bloquear la UI.
  Future<void> registrarDispositivoFcm(String tokenFcm) async {
    final limpio = tokenFcm.trim();
    if (limpio.isEmpty) return;
    _ultimoTokenFcm = limpio;

    if (!await _tokenStorage.hasToken()) return;
    try {
      await _dio.post(
        '/Usuarios/dispositivo-fcm',
        data: {'tokenFcm': limpio, 'plataforma': _plataformaActual()},
      );
    } catch (_) {
      // No interrumpe la experiencia si aún no hay conectividad o FCM en develop
    }
  }

  /// Desactiva el token FCM actual en servidor antes de limpiar la sesión local.
  Future<void> desactivarDispositivoFcm() async {
    final tokenFcm = _ultimoTokenFcm;
    if (tokenFcm == null || tokenFcm.isEmpty) return;
    try {
      await _dio.put(
        '/Usuarios/dispositivo-fcm/desactivar',
        data: {'tokenFcm': tokenFcm},
      );
    } catch (_) {
      // Si el JWT ya venció, el cierre local continúa normalmente
    }
  }

  /// Cierra sesión desactivando primero el dispositivo FCM y luego eliminando el token local.
  Future<void> logout() async {
    await desactivarDispositivoFcm();
    await _tokenStorage.deleteToken();
  }

  /// Registra un nuevo cliente y autentica su sesión automáticamente.
  Future<bool> registrarCliente({
    required String nombreCompleto,
    required String email,
    required String password,
    required String telefono,
    String direccionPrincipal = 'Por definir',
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

      if (response.data is Map && response.data['token'] != null) {
        await _tokenStorage.saveToken(response.data['token']);
        if (_ultimoTokenFcm != null) {
          await registrarDispositivoFcm(_ultimoTokenFcm!);
        }
        return true;
      }

      return await login(email, password);
    } on DioException catch (e) {
      final mensajeError = e.response?.data is Map
          ? (e.response?.data['mensaje'] ??
                e.response?.data['Mensaje'] ??
                'Error al registrar usuario')
          : 'Error de conexión al registrar';
      throw Exception(mensajeError);
    }
  }
}
