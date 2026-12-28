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
      mensaje:
          json['mensaje'] ?? json['Mensaje'] ?? 'Servicio solicitado con éxito',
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
/// Reglas UI/Negocio: Estado, ventana UTC, penalización/reembolso y operador provienen exclusivamente del Backend.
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
  final DateTime? fechaLlegadaOperadorUtc;
  final DateTime? fechaLimiteConfirmacionUtc;
  final DateTime? fechaConfirmacionClienteUtc;
  final DateTime? fechaFinalizacionUtc;
  final bool tieneDiscrepanciaHorario;
  final String? motivoCancelacion;
  final int montoPenalizacion;
  final int montoReembolso;
  final bool yaCalificadaPorUsuario;
  final bool pagoConfirmado;
  final DateTime? fechaPagoConfirmadoUtc;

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
    this.fechaLlegadaOperadorUtc,
    this.fechaLimiteConfirmacionUtc,
    this.fechaConfirmacionClienteUtc,
    this.fechaFinalizacionUtc,
    this.tieneDiscrepanciaHorario = false,
    this.motivoCancelacion,
    this.montoPenalizacion = 0,
    this.montoReembolso = 0,
    this.yaCalificadaPorUsuario = false,
    this.pagoConfirmado = false,
    this.fechaPagoConfirmadoUtc,
  });

  bool get esCancelable => estado == 'Pendiente' || estado == 'Asignada';

  factory CitaCliente.fromJson(Map<String, dynamic> json) {
    DateTime? parseOpcional(String camel, String pascal) {
      final raw = json[camel] ?? json[pascal];
      return raw != null ? DateTime.tryParse(raw.toString()) : null;
    }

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
      fechaLlegadaOperadorUtc: parseOpcional(
        'fechaLlegadaOperadorUtc',
        'FechaLlegadaOperadorUtc',
      ),
      fechaLimiteConfirmacionUtc: parseOpcional(
        'fechaLimiteConfirmacionUtc',
        'FechaLimiteConfirmacionUtc',
      ),
      fechaConfirmacionClienteUtc: parseOpcional(
        'fechaConfirmacionClienteUtc',
        'FechaConfirmacionClienteUtc',
      ),
      fechaFinalizacionUtc: parseOpcional(
        'fechaFinalizacionUtc',
        'FechaFinalizacionUtc',
      ),
      tieneDiscrepanciaHorario:
          json['tieneDiscrepanciaHorario'] ??
          json['TieneDiscrepanciaHorario'] ??
          false,
      motivoCancelacion:
          (json['motivoCancelacion'] ?? json['MotivoCancelacion'])?.toString(),
      montoPenalizacion:
          ((json['montoPenalizacion'] ?? json['MontoPenalizacion'] ?? 0) as num)
              .toInt(),
      montoReembolso:
          ((json['montoReembolso'] ?? json['MontoReembolso'] ?? 0) as num)
              .toInt(),
      yaCalificadaPorUsuario:
          json['yaCalificadaPorUsuario'] ??
          json['YaCalificadaPorUsuario'] ??
          false,
      pagoConfirmado: json['pagoConfirmado'] ?? json['PagoConfirmado'] ?? false,
      fechaPagoConfirmadoUtc: parseOpcional(
        'fechaPagoConfirmadoUtc',
        'FechaPagoConfirmadoUtc',
      ),
    );
  }
}

/// Respuesta oficial devuelta por POST /api/Pagos/citas/{citaId}/checkout.
///
/// Contexto: App Cliente - Inicio de pago 100 % anticipado vía MercadoPago.
/// Reglas UI/Negocio: El monto y urlCheckout provienen exclusivamente del servidor.
class RespuestaCheckout {
  final int pagoId;
  final int citaId;
  final String proveedor;
  final String estado;
  final int monto;
  final String moneda;
  final String? urlCheckout;
  final bool yaPagado;
  final String mensaje;

  const RespuestaCheckout({
    required this.pagoId,
    required this.citaId,
    required this.proveedor,
    required this.estado,
    required this.monto,
    required this.moneda,
    this.urlCheckout,
    required this.yaPagado,
    required this.mensaje,
  });

  factory RespuestaCheckout.fromJson(Map<String, dynamic> json) {
    return RespuestaCheckout(
      pagoId: ((json['pagoId'] ?? json['PagoId'] ?? 0) as num).toInt(),
      citaId: ((json['citaId'] ?? json['CitaId'] ?? 0) as num).toInt(),
      proveedor: (json['proveedor'] ?? json['Proveedor'] ?? 'MERCADOPAGO')
          .toString(),
      estado: (json['estado'] ?? json['Estado'] ?? 'Pendiente').toString(),
      monto: ((json['monto'] ?? json['Monto'] ?? 0) as num).toInt(),
      moneda: (json['moneda'] ?? json['Moneda'] ?? 'COP').toString(),
      urlCheckout: (json['urlCheckout'] ?? json['UrlCheckout'])?.toString(),
      yaPagado: json['yaPagado'] ?? json['YaPagado'] ?? false,
      mensaje: (json['mensaje'] ?? json['Mensaje'] ?? '').toString(),
    );
  }
}

final citasRepositoryProvider = Provider<CitasRepository>((ref) {
  return CitasRepository(ref.read(dioProvider));
});

/// Repositorio encargado de cotizar, solicitar, consultar, confirmar llegada, cancelar y calificar Citas.
///
/// Contexto: App Cliente - Ciclo completo de gestión de Citas.
/// Reglas UI/Negocio: Delega cálculo financiero, tiempos UTC, penalizaciones y calificaciones al servidor.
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
      throw Exception(_extraerError(e, 'No se pudo obtener la cotización'));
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
      throw Exception(_extraerError(e, 'No se pudo procesar la solicitud'));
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
      throw Exception(_extraerError(e, 'No se pudieron cargar tus servicios'));
    }
  }

  /// GET /api/Citas/{id} (estado en vivo de una cita propia).
  Future<CitaCliente> getDetalleCita(int citaId) async {
    try {
      final response = await _dio.get('/Citas/$citaId');
      return CitaCliente.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw Exception(
        _extraerError(e, 'No se pudo consultar el estado del servicio'),
      );
    }
  }

  /// PUT /api/Citas/{id}/confirmar-llegada (valida ventana UTC en servidor).
  Future<String> confirmarLlegada(int citaId) async {
    try {
      final response = await _dio.put('/Citas/$citaId/confirmar-llegada');
      final data = response.data as Map<String, dynamic>;
      return (data['mensaje'] ?? data['Mensaje'] ?? 'Llegada confirmada')
          .toString();
    } on DioException catch (e) {
      throw Exception(
        _extraerError(e, 'No se pudo confirmar la llegada del prestador'),
      );
    }
  }

  /// POST /api/Citas/{id}/calificar (calificación bidireccional al prestador).
  Future<String> calificarCita({
    required int citaId,
    required int puntaje,
    String? comentario,
  }) async {
    try {
      final comentarioLimpio = comentario?.trim();
      final response = await _dio.post(
        '/Citas/$citaId/calificar',
        data: {
          'puntaje': puntaje,
          if (comentarioLimpio != null && comentarioLimpio.isNotEmpty)
            'comentario': comentarioLimpio,
        },
      );
      final data = response.data as Map<String, dynamic>;
      return (data['mensaje'] ?? data['Mensaje'] ?? 'Calificación registrada')
          .toString();
    } on DioException catch (e) {
      throw Exception(_extraerError(e, 'No se pudo registrar la calificación'));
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
      throw Exception(_extraerError(e, 'No se pudo cancelar el servicio'));
    }
  }

  /// POST /api/Pagos/citas/{citaId}/checkout (genera o recupera Checkout Pro MercadoPago).
  Future<RespuestaCheckout> crearCheckoutCita(int citaId) async {
    try {
      final response = await _dio.post('/Pagos/citas/$citaId/checkout');
      return RespuestaCheckout.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw Exception(_extraerError(e, 'No se pudo generar el enlace de pago'));
    }
  }

  /// POST /api/Pagos/citas/{citaId}/verificar (reconcilia contra API MercadoPago al volver del navegador).
  Future<EstadoPagoCita> verificarPagoCita(int citaId) async {
    try {
      final response = await _dio.post('/Pagos/citas/$citaId/verificar');
      return EstadoPagoCita.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw Exception(
        _extraerError(e, 'No se pudo verificar el estado de tu pago'),
      );
    }
  }

  String _extraerError(DioException e, String fallback) {
    if (e.response?.data is Map) {
      final data = e.response!.data as Map;
      final msg =
          data['mensaje'] ??
          data['Mensaje'] ??
          data['message'] ??
          data['Message'];
      if (msg != null && msg.toString().trim().isNotEmpty) {
        return msg.toString();
      }
    }
    return fallback;
  }
}

/// Estado financiero oficial devuelto por POST /api/Pagos/citas/{citaId}/verificar.
///
/// Contexto: App Cliente - Reconciliación servidor-a-servidor al regresar desde Checkout Pro.
/// Reglas UI/Negocio: El estado confirmado y montos provienen exclusivamente del Backend (.NET 10).
class EstadoPagoCita {
  final int citaId;
  final bool pagoConfirmado;
  final DateTime? fechaPagoConfirmadoUtc;
  final int montoServicio;
  final int? pagoId;
  final String? proveedor;
  final String? estadoPago;
  final int montoReembolsado;

  const EstadoPagoCita({
    required this.citaId,
    required this.pagoConfirmado,
    this.fechaPagoConfirmadoUtc,
    required this.montoServicio,
    this.pagoId,
    this.proveedor,
    this.estadoPago,
    this.montoReembolsado = 0,
  });

  factory EstadoPagoCita.fromJson(Map<String, dynamic> json) {
    final fechaRaw =
        json['fechaPagoConfirmadoUtc'] ?? json['FechaPagoConfirmadoUtc'];
    return EstadoPagoCita(
      citaId: ((json['citaId'] ?? json['CitaId'] ?? 0) as num).toInt(),
      pagoConfirmado: json['pagoConfirmado'] ?? json['PagoConfirmado'] ?? false,
      fechaPagoConfirmadoUtc: fechaRaw != null
          ? DateTime.tryParse(fechaRaw.toString())
          : null,
      montoServicio:
          ((json['montoServicio'] ?? json['MontoServicio'] ?? 0) as num)
              .toInt(),
      pagoId: ((json['pagoId'] ?? json['PagoId']) as num?)?.toInt(),
      proveedor: (json['proveedor'] ?? json['Proveedor'])?.toString(),
      estadoPago: (json['estadoPago'] ?? json['EstadoPago'])?.toString(),
      montoReembolsado:
          ((json['montoReembolsado'] ?? json['MontoReembolsado'] ?? 0) as num)
              .toInt(),
    );
  }
}
