import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';

import '../config/environment.dart';
import '../storage/secure_storage_provider.dart';

/// Provee el cliente HTTP Dio configurado con JWT para la App Cliente.
///
/// Contexto: App Cliente - Infraestructura de red transversal.
/// Reglas UI/Negocio: Inyecta el Bearer token almacenado y restringe logs detallados únicamente a modo debug.
final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: Environment.apiUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {'Content-Type': 'application/json'},
    ),
  );

  final tokenStorage = ref.read(tokenStorageProvider);

  // 1. Interceptor de Lógica (Autenticación y Errores)
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await tokenStorage.getToken();
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        return handler.next(options);
      },
      onError: (DioException e, handler) {
        if (e.response?.statusCode == 401) {
          tokenStorage.deleteToken();
          // Aquí podríamos forzar la redirección al login
        }
        return handler.next(e);
      },
    ),
  );

  // 2. Interceptor de Logs (PrettyDioLogger) solo en modo Debug para no exponer tokens/credenciales en Release
  if (kDebugMode) {
    dio.interceptors.add(
      PrettyDioLogger(
        requestHeader: true,
        requestBody: true,
        responseBody: true,
        responseHeader: false,
        error: true,
        compact: true,
        maxWidth: 90,
      ),
    );
  }

  return dio;
});
