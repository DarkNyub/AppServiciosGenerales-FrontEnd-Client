import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';

/// Ítem individual dentro de la cotización oficial calculada en el Backend.
class ItemTarifa {
  final String codigo;
  final String concepto;
  final int valor;

  const ItemTarifa({
    required this.codigo,
    required this.concepto,
    required this.valor,
  });

  factory ItemTarifa.fromJson(Map<String, dynamic> json) {
    return ItemTarifa(
      codigo: json['codigo'] ?? json['Codigo'] ?? '',
      concepto: json['concepto'] ?? json['Concepto'] ?? '',
      valor: ((json['valor'] ?? json['Valor'] ?? 0) as num).toInt(),
    );
  }
}

/// Respuesta oficial devuelta por POST /api/Citas/cotizar.
///
/// Contexto: App Cliente - Previsualización del desglose financiero antes de confirmar.
/// Reglas UI/Negocio: Todos los montos e ítems son calculados exclusivamente en el Backend (.NET 10).
class CotizacionCita {
  final int actividadId;
  final int ciudadId;
  final String ciudadNombre;
  final String moneda;
  final List<ItemTarifa> items;
  final int precioTotal;
  final String desgloseJson;

  const CotizacionCita({
    required this.actividadId,
    required this.ciudadId,
    required this.ciudadNombre,
    required this.moneda,
    required this.items,
    required this.precioTotal,
    required this.desgloseJson,
  });

  factory CotizacionCita.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] ?? json['Items'] ?? []) as List;
    return CotizacionCita(
      actividadId: json['actividadId'] ?? json['ActividadId'] ?? 0,
      ciudadId: json['ciudadId'] ?? json['CiudadId'] ?? 0,
      ciudadNombre: json['ciudadNombre'] ?? json['CiudadNombre'] ?? '',
      moneda: json['moneda'] ?? json['Moneda'] ?? 'COP',
      items: rawItems
          .map((e) => ItemTarifa.fromJson(e as Map<String, dynamic>))
          .toList(),
      precioTotal: ((json['precioTotal'] ?? json['PrecioTotal'] ?? 0) as num)
          .toInt(),
      desgloseJson: json['desgloseJson'] ?? json['DesgloseJson'] ?? '{}',
    );
  }
}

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

final citasRepositoryProvider = Provider<CitasRepository>((ref) {
  return CitasRepository(ref.read(dioProvider));
});

/// Repositorio encargado de cotizar y enviar solicitudes de Cita al Backend Central.
///
/// Contexto: App Cliente - Cotización y creación de Citas.
/// Reglas UI/Negocio: Nunca envía montos ni recargos; delega 100 % el cálculo al servidor.
class CitasRepository {
  final Dio _dio;

  CitasRepository(this._dio);

  /// Consulta la cotización oficial en servidor para la actividad, fecha y ciudad elegidas.
  Future<CotizacionCita> cotizarCita({
    required int actividadId,
    required DateTime fechaProgramada,
    int? ciudadId,
  }) async {
    try {
      final response = await _dio.post(
        '/Citas/cotizar',
        data: {
          'actividadId': actividadId,
          'fechaProgramada': fechaProgramada.toUtc().toIso8601String(),
          'ciudadId': ciudadId,
        },
      );

      return CotizacionCita.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      final mensajeError = e.response?.data is Map
          ? (e.response?.data['mensaje'] ??
                e.response?.data['Mensaje'] ??
                'No se pudo obtener la cotización')
          : 'Error de conexión al cotizar el servicio';
      throw Exception(mensajeError);
    }
  }

  /// Envía la solicitud de cita con dirección, coordenadas GPS, ciudad y medio de pago elegido.
  Future<RespuestaCita> solicitarCita({
    required int actividadId,
    required DateTime fechaProgramada,
    required String direccionServicio,
    required double latitudServicio,
    required double longitudServicio,
    required double latitudSolicitud,
    required double longitudSolicitud,
    int? medioPagoId,
    int? ciudadId,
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
          'ciudadId': ciudadId,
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
