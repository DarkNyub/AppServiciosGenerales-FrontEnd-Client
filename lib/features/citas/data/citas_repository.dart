import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';

/// Modelo de respuesta oficial devuelto por POST /api/Citas/solicitar.
///
/// Contexto: App Cliente - Confirmación de solicitud de Cita.
/// Reglas UI/Negocio: El totalPagar y desgloseJson provienen exclusivamente del Backend (.NET 10).
class RespuestaCita {
  final String mensaje;
  final int? citaId;
  final int? totalPagar;
  final String? desgloseJson;

  RespuestaCita({
    required this.mensaje,
    this.citaId,
    this.totalPagar,
    this.desgloseJson,
  });

  factory RespuestaCita.fromJson(Map<String, dynamic> json) {
    return RespuestaCita(
      mensaje: json['mensaje'] ?? json['Mensaje'] ?? 'Cita creada con éxito',
      citaId: json['citaId'] ?? json['CitaId'],
      totalPagar: json['totalPagar'] ?? json['TotalPagar'],
      desgloseJson: json['desgloseJson'] ?? json['DesgloseJson'],
    );
  }
}

/// Provider del repositorio de Citas para App Cliente.
final citasRepositoryProvider = Provider<CitasRepository>((ref) {
  return CitasRepository(ref.read(dioProvider));
});

/// Repositorio encargado de enviar solicitudes de Cita al Backend Central.
///
/// Contexto: App Cliente - Creación de Citas.
/// Reglas UI/Negocio: Nunca envía montos ni recargos; el servidor calcula PrecioServicio y PrecioTotal.
class CitasRepository {
  final Dio _dio;

  CitasRepository(this._dio);

  /// Envía la solicitud de cita con dirección, coordenadas GPS y medio de pago elegido.
  Future<RespuestaCita> solicitarCita({
    required int actividadId,
    required DateTime fechaProgramada,
    required String direccionServicio,
    required double latitudServicio,
    required double longitudServicio,
    required double latitudSolicitud,
    required double longitudSolicitud,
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
          'medioPagoId': medioPagoId,
        },
      );

      return RespuestaCita.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      final mensajeError = e.response?.data is Map
          ? (e.response?.data['mensaje'] ??
                e.response?.data['Mensaje'] ??
                'No se pudo procesar la solicitud')
          : 'Error de conexión al solicitar el servicio';
      throw Exception(mensajeError);
    }
  }
}
