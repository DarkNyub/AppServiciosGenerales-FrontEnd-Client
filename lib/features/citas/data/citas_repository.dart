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

/// Respuesta de usuario para un campo dinámico configurado en la Actividad.
class RespuestaCampoInput {
  final int campoActividadId;
  final String valor;

  const RespuestaCampoInput({
    required this.campoActividadId,
    required this.valor,
  });

  Map<String, dynamic> toJson() => {
    'campoActividadId': campoActividadId,
    'valor': valor,
  };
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

/// Modelo de respuesta oficial devuelto por POST /api/Citas/solicitar (única o recurrente).
///
/// Contexto: App Cliente - Confirmación de solicitud de Cita.
/// Reglas UI/Negocio: El totalPagar, desgloseJson y citasCreadasIds provienen exclusivamente del Backend.
class RespuestaCita {
  final String mensaje;
  final int? citaId;
  final int? totalPagar;
  final String? desgloseJson;
  final String? grupoRecurrenciaId;
  final List<int> citasCreadasIds;
  final int cantidadCitas;

  RespuestaCita({
    required this.mensaje,
    this.citaId,
    this.totalPagar,
    this.desgloseJson,
    this.grupoRecurrenciaId,
    this.citasCreadasIds = const [],
    this.cantidadCitas = 1,
  });

  factory RespuestaCita.fromJson(Map<String, dynamic> json) {
    final rawIds =
        (json['citasCreadasIds'] ?? json['CitasCreadasIds']) as List?;
    final ids = rawIds == null
        ? const <int>[]
        : rawIds.map((e) => (e as num).toInt()).toList();
    return RespuestaCita(
      mensaje: json['mensaje'] ?? json['Mensaje'] ?? 'Cita creada con éxito',
      citaId: json['citaId'] ?? json['CitaId'],
      totalPagar: json['totalPagar'] ?? json['TotalPagar'],
      desgloseJson: json['desgloseJson'] ?? json['DesgloseJson'],
      grupoRecurrenciaId:
          json['grupoRecurrenciaId'] ?? json['GrupoRecurrenciaId'],
      citasCreadasIds: ids,
      cantidadCitas:
          ((json['cantidadCitas'] ?? json['CantidadCitas'] ?? 1) as num)
              .toInt(),
    );
  }
}

/// Resumen operativo en vivo de una Cita perteneciente al cliente autenticado.
///
/// Contexto: App Cliente - Seguimiento en BuscandoOperadorScreen y pestaña Actividad.
/// Reglas UI/Negocio: Estado y datos del operador provienen directamente del Backend (.NET 10).
class CitaCliente {
  final int citaId;
  final int estadoId;
  final String estado;
  final int actividadId;
  final String actividadNombre;
  final String ciudadNombre;
  final DateTime fechaSolicitudUtc;
  final DateTime fechaProgramadaUtc;
  final String direccionServicio;
  final int precioTotal;
  final String? medioPagoNombre;
  final String? grupoRecurrenciaId;
  final int? indiceRecurrencia;
  final int? operadorId;
  final String? operadorNombre;
  final String? operadorTelefono;

  const CitaCliente({
    required this.citaId,
    required this.estadoId,
    required this.estado,
    required this.actividadId,
    required this.actividadNombre,
    required this.ciudadNombre,
    required this.fechaSolicitudUtc,
    required this.fechaProgramadaUtc,
    required this.direccionServicio,
    required this.precioTotal,
    this.medioPagoNombre,
    this.grupoRecurrenciaId,
    this.indiceRecurrencia,
    this.operadorId,
    this.operadorNombre,
    this.operadorTelefono,
  });

  bool get esCancelable => estado == 'Pendiente' || estado == 'Asignada';

  factory CitaCliente.fromJson(Map<String, dynamic> json) {
    final solicitudRaw =
        (json['fechaSolicitudUtc'] ?? json['FechaSolicitudUtc'] ?? '')
            .toString();
    final programadaRaw =
        (json['fechaProgramadaUtc'] ?? json['FechaProgramadaUtc'] ?? '')
            .toString();

    return CitaCliente(
      citaId: ((json['citaId'] ?? json['CitaId'] ?? 0) as num).toInt(),
      estadoId: ((json['estadoId'] ?? json['EstadoId'] ?? 0) as num).toInt(),
      estado: (json['estado'] ?? json['Estado'] ?? 'Pendiente').toString(),
      actividadId: ((json['actividadId'] ?? json['ActividadId'] ?? 0) as num)
          .toInt(),
      actividadNombre:
          (json['actividadNombre'] ?? json['ActividadNombre'] ?? '').toString(),
      ciudadNombre: (json['ciudadNombre'] ?? json['CiudadNombre'] ?? '')
          .toString(),
      fechaSolicitudUtc:
          DateTime.tryParse(solicitudRaw) ?? DateTime.now().toUtc(),
      fechaProgramadaUtc:
          DateTime.tryParse(programadaRaw) ?? DateTime.now().toUtc(),
      direccionServicio:
          (json['direccionServicio'] ?? json['DireccionServicio'] ?? '')
              .toString(),
      precioTotal: ((json['precioTotal'] ?? json['PrecioTotal'] ?? 0) as num)
          .toInt(),
      medioPagoNombre: (json['medioPagoNombre'] ?? json['MedioPagoNombre'])
          ?.toString(),
      grupoRecurrenciaId:
          (json['grupoRecurrenciaId'] ?? json['GrupoRecurrenciaId'])
              ?.toString(),
      indiceRecurrencia:
          ((json['indiceRecurrencia'] ?? json['IndiceRecurrencia']) as num?)
              ?.toInt(),
      operadorId: ((json['operadorId'] ?? json['OperadorId']) as num?)?.toInt(),
      operadorNombre: (json['operadorNombre'] ?? json['OperadorNombre'])
          ?.toString(),
      operadorTelefono: (json['operadorTelefono'] ?? json['OperadorTelefono'])
          ?.toString(),
    );
  }
}

final citasRepositoryProvider = Provider<CitasRepository>((ref) {
  return CitasRepository(ref.read(dioProvider));
});

/// Repositorio encargado de cotizar, solicitar, consultar y cancelar Citas contra el Backend Central.
///
/// Contexto: App Cliente - Cotización, creación (única o recurrente), seguimiento y cancelación de Citas.
/// Reglas UI/Negocio: Nunca envía montos; consulta estados en vivo y delega reglas 100 % al servidor.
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

  /// Envía la solicitud de cita única o recurrente con respuestas dinámicas y consentimiento Ley 1581.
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
    List<RespuestaCampoInput>? respuestasCampos,
    bool aceptaTratamientoDatosSensibles = false,
    List<DateTime>? fechasAdicionales,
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
          if (respuestasCampos != null && respuestasCampos.isNotEmpty)
            'respuestasCampos': respuestasCampos
                .map((r) => r.toJson())
                .toList(),
          'aceptaTratamientoDatosSensibles': aceptaTratamientoDatosSensibles,
          if (fechasAdicionales != null && fechasAdicionales.isNotEmpty)
            'fechasAdicionales': fechasAdicionales
                .map((f) => f.toUtc().toIso8601String())
                .toList(),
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

  /// GET /api/Citas/mis-citas (historial y servicios activos del cliente).
  Future<List<CitaCliente>> getMisCitas() async {
    try {
      final response = await _dio.get('/Citas/mis-citas');
      return (response.data as List)
          .map((e) => CitaCliente.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      final mensajeError = e.response?.data is Map
          ? (e.response?.data['mensaje'] ??
                e.response?.data['Mensaje'] ??
                'No se pudieron cargar tus servicios')
          : 'Error de conexión al consultar tus servicios';
      throw Exception(mensajeError);
    }
  }

  /// GET /api/Citas/{id} (estado en vivo de una cita propia).
  Future<CitaCliente> getDetalleCita(int citaId) async {
    try {
      final response = await _dio.get('/Citas/$citaId');
      return CitaCliente.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      final mensajeError = e.response?.data is Map
          ? (e.response?.data['mensaje'] ??
                e.response?.data['Mensaje'] ??
                'No se pudo consultar el estado de la cita')
          : 'Error de conexión al consultar la cita';
      throw Exception(mensajeError);
    }
  }

  /// Cancela una cita puntual o las sesiones subsecuentes de su grupo recurrente.
  Future<int> cancelarCita({
    required int citaId,
    bool cancelarSubsecuentes = false,
  }) async {
    try {
      final response = await _dio.put(
        '/Citas/$citaId/cancelar',
        data: {'cancelarSubsecuentes': cancelarSubsecuentes},
      );
      final data = response.data as Map<String, dynamic>;
      return ((data['cantidadCanceladas'] ?? data['CantidadCanceladas'] ?? 1)
              as num)
          .toInt();
    } on DioException catch (e) {
      final mensajeError = e.response?.data is Map
          ? (e.response?.data['mensaje'] ??
                e.response?.data['Mensaje'] ??
                'No se pudo cancelar la cita')
          : 'Error de conexión al cancelar la cita';
      throw Exception(mensajeError);
    }
  }
}
