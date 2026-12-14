import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';

/// Estructura flexible para auditoría de precios, abonos y recargos.
/// Se serializa como texto JSON para enviarse en el campo 'precioServicio'.
class DesglosePrecio {
  final int precioBase;
  final int recargoTransporte;
  final List<Map<String, dynamic>> recargosAdicionales;

  DesglosePrecio({
    required this.precioBase,
    required this.recargoTransporte,
    this.recargosAdicionales = const [],
  });

  /// Calcula la sumatoria total (base + transporte + cualquier recargo futuro)
  int get total {
    final sumaExtras = recargosAdicionales.fold<int>(
      0,
      (acumulado, item) => acumulado + ((item['valor'] as num?)?.toInt() ?? 0),
    );
    return precioBase + recargoTransporte + sumaExtras;
  }

  /// Convierte el desglose a un Map estándar
  Map<String, dynamic> toJson() => {
    'precioServicio': precioBase,
    'recargoTransporte': recargoTransporte,
    'recargosAdicionales': recargosAdicionales,
    'total': total,
  };

  /// Serializa el objeto a cadena JSON lista para guardar en BD (TXT/JSON)
  String toJsonString() => jsonEncode(toJson());
}

/// Modelo de respuesta que devuelve el endpoint POST /api/Citas/solicitar
class RespuestaCita {
  final String mensaje;
  final int? citaId;
  final int? totalPagar;

  RespuestaCita({required this.mensaje, this.citaId, this.totalPagar});

  factory RespuestaCita.fromJson(Map<String, dynamic> json) {
    return RespuestaCita(
      mensaje: json['mensaje'] ?? json['Mensaje'] ?? 'Cita creada con éxito',
      citaId: json['citaId'] ?? json['CitaId'],
      totalPagar: json['totalPagar'] ?? json['TotalPagar'],
    );
  }
}

/// Provider del repositorio de Citas
final citasRepositoryProvider = Provider<CitasRepository>((ref) {
  return CitasRepository(ref.read(dioProvider));
});

/// Repositorio encargado de la comunicación HTTP para el módulo de Citas
class CitasRepository {
  final Dio _dio;

  CitasRepository(this._dio);

  /// Envía la solicitud de cita con coordenadas GPS, JSON de auditoría y medio de pago
  Future<RespuestaCita> solicitarCita({
    required int actividadId,
    required DateTime fechaProgramada,
    required String direccionServicio,
    required double latitudServicio,
    required double longitudServicio,
    required double latitudSolicitud,
    required double longitudSolicitud,
    required DesglosePrecio desglosePrecio,
    int? medioPagoId,
  }) async {
    try {
      final response = await _dio.post(
        '/Citas/solicitar',
        data: {
          'actividadId': actividadId,
          'fechaProgramada': fechaProgramada.toUtc().toIso8601String(),
          'direccionServicio': direccionServicio,
          'latitudServicio': latitudServicio,
          'longitudServicio': longitudServicio,
          'latitudSolicitud': latitudSolicitud,
          'longitudSolicitud': longitudSolicitud,
          'precioServicio': desglosePrecio.toJsonString(),
          'medioPagoId': medioPagoId,
        },
      );

      return RespuestaCita.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      final mensajeError = e.response?.data is Map
          ? (e.response?.data['mensaje'] ?? 'No se pudo procesar la solicitud')
          : 'Error de conexión al solicitar el servicio';
      throw Exception(mensajeError);
    }
  }
}
