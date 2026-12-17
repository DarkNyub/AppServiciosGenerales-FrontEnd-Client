import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';

/// Modelo de categoría de servicio con soporte de imagen desde repositorio de catálogo.
///
/// Contexto: App Cliente - Exploración en pantalla principal.
/// Reglas UI/Negocio: Solo se muestran categorías activas gobernadas desde PostgreSQL.
class Categoria {
  final int id;
  final String nombre;
  final String? imagenUrl;
  final bool activo;

  Categoria({
    required this.id,
    required this.nombre,
    this.imagenUrl,
    required this.activo,
  });

  factory Categoria.fromJson(Map<String, dynamic> json) {
    return Categoria(
      id: json['id'] ?? json['Id'],
      nombre: json['nombre'] ?? json['Nombre'] ?? '',
      imagenUrl: json['imagenUrl'] ?? json['ImagenUrl'],
      activo: json['activo'] ?? json['Activo'] ?? true,
    );
  }
}

/// Modelo de actividad de servicio con soporte de imagen y tarifa base referencial.
class Actividad {
  final int id;
  final int categoriaId;
  final String nombre;
  final double precioBase;
  final bool requiereEquipo;
  final String? imagenUrl;
  final bool activo;

  Actividad({
    required this.id,
    required this.categoriaId,
    required this.nombre,
    required this.precioBase,
    required this.requiereEquipo,
    this.imagenUrl,
    required this.activo,
  });

  factory Actividad.fromJson(Map<String, dynamic> json) {
    return Actividad(
      id: json['id'] ?? json['Id'],
      categoriaId: json['categoriaId'] ?? json['CategoriaId'],
      nombre: json['nombre'] ?? json['Nombre'] ?? '',
      precioBase: (json['precioBase'] ?? json['PrecioBase'] ?? 0).toDouble(),
      requiereEquipo: json['requiereEquipo'] ?? json['RequiereEquipo'] ?? false,
      imagenUrl: json['imagenUrl'] ?? json['ImagenUrl'],
      activo: json['activo'] ?? json['Activo'] ?? true,
    );
  }
}

/// Modelo de campo dinámico configurable para una Actividad (OCP / Ley 1581).
///
/// Contexto: App Cliente - Formulario dinámico previo a confirmar una Cita.
/// Reglas UI/Negocio: Renderiza controles según tipoDato y activa consentimiento Ley 1581 si esDatoSensible es true.
class CampoActividad {
  final int id;
  final int actividadId;
  final String clave;
  final String etiqueta;
  final String tipoDato;
  final String? opcionesJson;
  final bool requerido;
  final bool esDatoSensible;
  final int orden;

  const CampoActividad({
    required this.id,
    required this.actividadId,
    required this.clave,
    required this.etiqueta,
    required this.tipoDato,
    this.opcionesJson,
    required this.requerido,
    required this.esDatoSensible,
    required this.orden,
  });

  /// Convierte opcionesJson a lista de textos cuando tipoDato es SELECCION.
  List<String> get opciones {
    if (opcionesJson == null || opcionesJson!.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(opcionesJson!);
      if (decoded is List) {
        return decoded.map((e) => e.toString()).toList();
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  factory CampoActividad.fromJson(Map<String, dynamic> json) {
    return CampoActividad(
      id: json['id'] ?? json['Id'],
      actividadId: json['actividadId'] ?? json['ActividadId'] ?? 0,
      clave: json['clave'] ?? json['Clave'] ?? '',
      etiqueta: json['etiqueta'] ?? json['Etiqueta'] ?? '',
      tipoDato: (json['tipoDato'] ?? json['TipoDato'] ?? 'TEXTO')
          .toString()
          .toUpperCase(),
      opcionesJson: json['opcionesJson'] ?? json['OpcionesJson'],
      requerido: json['requerido'] ?? json['Requerido'] ?? false,
      esDatoSensible: json['esDatoSensible'] ?? json['EsDatoSensible'] ?? false,
      orden: ((json['orden'] ?? json['Orden'] ?? 0) as num).toInt(),
    );
  }
}

/// Modelo de ciudad con cobertura operativa activa devuelta por el Backend.
///
/// Contexto: App Cliente - Cobertura y cotización por ciudad (OCP).
/// Reglas UI/Negocio: En MVP Bogotá D.C. se autoselecciona cuando existe 1 sola ciudad activa.
class Ciudad {
  final int id;
  final String nombre;
  final String codigoDane;
  final String departamentoNombre;
  final String paisNombre;
  final String moneda;
  final double latitud;
  final double longitud;

  const Ciudad({
    required this.id,
    required this.nombre,
    required this.codigoDane,
    required this.departamentoNombre,
    required this.paisNombre,
    required this.moneda,
    required this.latitud,
    required this.longitud,
  });

  factory Ciudad.fromJson(Map<String, dynamic> json) {
    return Ciudad(
      id: json['id'] ?? json['Id'],
      nombre: json['nombre'] ?? json['Nombre'] ?? '',
      codigoDane: json['codigoDane'] ?? json['CodigoDane'] ?? '',
      departamentoNombre:
          json['departamentoNombre'] ?? json['DepartamentoNombre'] ?? '',
      paisNombre: json['paisNombre'] ?? json['PaisNombre'] ?? '',
      moneda: json['moneda'] ?? json['Moneda'] ?? 'COP',
      latitud: ((json['latitud'] ?? json['Latitud'] ?? 0) as num).toDouble(),
      longitud: ((json['longitud'] ?? json['Longitud'] ?? 0) as num).toDouble(),
    );
  }
}

/// Modelo de medio de pago activo configurado en base de datos con su logo oficial.
///
/// Contexto: App Cliente - Selección de método de pago sin íconos hardcodeados.
/// Reglas UI/Negocio: Usa imagenUrl desde BD y solo muestra fallback neutro si viene vacía.
class MedioPago {
  final int id;
  final String nombre;
  final String codigo;
  final bool esPorApi;
  final String tipoIntegracion;
  final bool aceptaMultiplesMonedas;
  final String monedaPorDefecto;
  final String? imagenUrl;

  MedioPago({
    required this.id,
    required this.nombre,
    required this.codigo,
    required this.esPorApi,
    required this.tipoIntegracion,
    required this.aceptaMultiplesMonedas,
    required this.monedaPorDefecto,
    this.imagenUrl,
  });

  factory MedioPago.fromJson(Map<String, dynamic> json) {
    return MedioPago(
      id: json['id'] ?? json['Id'],
      nombre: json['nombre'] ?? json['Nombre'] ?? '',
      codigo: json['codigo'] ?? json['Codigo'] ?? '',
      esPorApi: json['esPorApi'] ?? json['EsPorApi'] ?? false,
      tipoIntegracion: json['tipoIntegracion'] ?? json['TipoIntegracion'] ?? '',
      aceptaMultiplesMonedas:
          json['aceptaMultiplesMonedas'] ??
          json['AceptaMultiplesMonedas'] ??
          false,
      monedaPorDefecto:
          json['monedaPorDefecto'] ?? json['MonedaPorDefecto'] ?? 'COP',
      imagenUrl: json['imagenUrl'] ?? json['ImagenUrl'],
    );
  }
}

/// Parámetros públicos operativos y listas de UI gobernados 100 % desde PostgreSQL.
///
/// Contexto: App Cliente - Configuración en caliente de reglas y opciones (Cero Hardcode).
/// Reglas UI/Negocio: Permite ajustar límites de fechas, recurrencia y catálogos de dirección sin recompilar.
class ParametrosPublicos {
  final int horasAnticipacionMinima;
  final int maximoDiasRecurrencia;
  final int maximoDiasProgramacion;
  final int ventanaConfirmacionMinutos;
  final int porcentajePenalizacionCancelacion;
  final List<String> tiposEdificio;
  final List<String> etiquetasUbicacion;

  const ParametrosPublicos({
    required this.horasAnticipacionMinima,
    required this.maximoDiasRecurrencia,
    required this.maximoDiasProgramacion,
    required this.ventanaConfirmacionMinutos,
    required this.porcentajePenalizacionCancelacion,
    required this.tiposEdificio,
    required this.etiquetasUbicacion,
  });

  factory ParametrosPublicos.fromList(List<dynamic> items) {
    final mapa = <String, String>{};
    for (final raw in items) {
      if (raw is Map<String, dynamic>) {
        final clave = (raw['clave'] ?? raw['Clave'] ?? '')
            .toString()
            .trim()
            .toUpperCase();
        final valor = (raw['valor'] ?? raw['Valor'] ?? '').toString().trim();
        if (clave.isNotEmpty) {
          mapa[clave] = valor;
        }
      }
    }

    int parseIntObligatorio(String clave) {
      final raw = mapa[clave];
      final parsed = raw != null ? int.tryParse(raw) : null;
      if (parsed == null) {
        throw Exception(
          'Parámetro del sistema faltante o inválido en BD: $clave',
        );
      }
      return parsed;
    }

    List<String> parseListaJsonObligatoria(String clave) {
      final raw = mapa[clave];
      if (raw == null || raw.isEmpty) {
        throw Exception('Lista de parámetros faltante en BD: $clave');
      }
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        throw Exception('Formato JSON inválido en parámetro de BD: $clave');
      }
      return decoded
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }

    return ParametrosPublicos(
      horasAnticipacionMinima: parseIntObligatorio('HORAS_ANTICIPACION_MINIMA'),
      maximoDiasRecurrencia: parseIntObligatorio('MAXIMO_DIAS_RECURRENCIA'),
      maximoDiasProgramacion: parseIntObligatorio('MAXIMO_DIAS_PROGRAMACION'),
      ventanaConfirmacionMinutos: parseIntObligatorio(
        'VENTANA_CONFIRMACION_MINUTOS',
      ),
      porcentajePenalizacionCancelacion: parseIntObligatorio(
        'PORCENTAJE_PENALIZACION_CANCELACION',
      ),
      tiposEdificio: parseListaJsonObligatoria('TIPOS_EDIFICIO'),
      etiquetasUbicacion: parseListaJsonObligatoria('ETIQUETAS_UBICACION'),
    );
  }
}

final catalogosRepositoryProvider = Provider<CatalogosRepository>((ref) {
  return CatalogosRepository(ref.read(dioProvider));
});

/// Repositorio HTTP de catálogos dinámicos y parámetros públicos para App Cliente.
///
/// Contexto: App Cliente - Exploración y parámetros de solicitud.
/// Reglas UI/Negocio: Consume únicamente catálogos y reglas activas desde el Backend (.NET 10).
class CatalogosRepository {
  final Dio _dio;

  CatalogosRepository(this._dio);

  Future<List<Categoria>> getCategorias() async {
    try {
      final response = await _dio.get('/Catalogos/categorias');
      return (response.data as List)
          .map((e) => Categoria.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extraerError(e, 'Error al cargar categorías'));
    }
  }

  Future<List<Actividad>> getActividades() async {
    try {
      final response = await _dio.get('/Catalogos/actividades');
      return (response.data as List)
          .map((e) => Actividad.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extraerError(e, 'Error al cargar actividades'));
    }
  }

  /// GET /api/Catalogos/actividades/{actividadId}/campos?etapa=Solicitud
  Future<List<CampoActividad>> getCamposSolicitudActividad(
    int actividadId,
  ) async {
    try {
      final response = await _dio.get(
        '/Catalogos/actividades/$actividadId/campos',
        queryParameters: {'etapa': 'Solicitud'},
      );
      return (response.data as List)
          .map((e) => CampoActividad.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw Exception(
        _extraerError(e, 'Error al cargar formulario de la actividad'),
      );
    }
  }

  /// GET /api/Catalogos/parametros-publicos
  Future<ParametrosPublicos> getParametrosPublicos() async {
    try {
      final response = await _dio.get('/Catalogos/parametros-publicos');
      return ParametrosPublicos.fromList(response.data as List);
    } on DioException catch (e) {
      throw Exception(
        _extraerError(e, 'Error al cargar parámetros del sistema'),
      );
    }
  }

  /// GET /api/Catalogos/ciudades
  Future<List<Ciudad>> getCiudades() async {
    try {
      final response = await _dio.get('/Catalogos/ciudades');
      return (response.data as List)
          .map((e) => Ciudad.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extraerError(e, 'Error al cargar ciudades activas'));
    }
  }

  /// GET /api/Catalogos/medios-pago
  Future<List<MedioPago>> getMediosPago() async {
    try {
      final response = await _dio.get('/Catalogos/medios-pago');
      return (response.data as List)
          .map((e) => MedioPago.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extraerError(e, 'Error al cargar medios de pago'));
    }
  }

  String _extraerError(DioException e, String fallback) {
    if (e.response?.data is Map) {
      return (e.response?.data['mensaje'] ??
              e.response?.data['Mensaje'] ??
              fallback)
          .toString();
    }
    return fallback;
  }
}
