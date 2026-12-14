import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';

// --- MODELOS EXACTOS ---
class Categoria {
  final int id;
  final String nombre;
  final bool activo;

  Categoria({required this.id, required this.nombre, required this.activo});

  factory Categoria.fromJson(Map<String, dynamic> json) {
    return Categoria(
      id: json['id'] ?? json['Id'],
      nombre: json['nombre'] ?? json['Nombre'],
      activo: json['activo'] ?? json['Activo'] ?? true,
    );
  }
}

class Actividad {
  final int id;
  final int categoriaId;
  final String nombre;
  final double precioBase;
  final bool requiereEquipo;
  final bool activo;

  Actividad({
    required this.id,
    required this.categoriaId,
    required this.nombre,
    required this.precioBase,
    required this.requiereEquipo,
    required this.activo,
  });

  factory Actividad.fromJson(Map<String, dynamic> json) {
    return Actividad(
      id: json['id'] ?? json['Id'],
      categoriaId: json['categoriaId'] ?? json['CategoriaId'],
      nombre: json['nombre'] ?? json['Nombre'],
      precioBase: (json['precioBase'] ?? json['PrecioBase'] ?? 0).toDouble(),
      requiereEquipo: json['requiereEquipo'] ?? json['RequiereEquipo'] ?? false,
      activo: json['activo'] ?? json['Activo'] ?? true,
    );
  }
}

class MedioPago {
  final int id;
  final String nombre;
  final String codigo;
  final bool esPorApi;
  final String tipoIntegracion;
  final bool aceptaMultiplesMonedas;
  final String monedaPorDefecto;

  MedioPago({
    required this.id,
    required this.nombre,
    required this.codigo,
    required this.esPorApi,
    required this.tipoIntegracion,
    required this.aceptaMultiplesMonedas,
    required this.monedaPorDefecto,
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
    );
  }
}

// --- PROVIDER Y REPOSITORIO (Lo que te faltaba) ---
final catalogosRepositoryProvider = Provider<CatalogosRepository>((ref) {
  return CatalogosRepository(ref.read(dioProvider));
});

class CatalogosRepository {
  final Dio _dio;

  CatalogosRepository(this._dio);

  Future<List<Categoria>> getCategorias() async {
    try {
      final response = await _dio.get('/Catalogos/categorias');
      return (response.data as List).map((e) => Categoria.fromJson(e)).toList();
    } on DioException catch (e) {
      throw Exception(
        e.response?.data['mensaje'] ?? 'Error al cargar categorías',
      );
    }
  }

  Future<List<Actividad>> getActividades() async {
    try {
      final response = await _dio.get('/Catalogos/actividades');
      return (response.data as List).map((e) => Actividad.fromJson(e)).toList();
    } on DioException catch (e) {
      throw Exception(
        e.response?.data['mensaje'] ?? 'Error al cargar actividades',
      );
    }
  }

  /// Obtiene únicamente los medios de pago activos configurados en base de datos
  Future<List<MedioPago>> getMediosPago() async {
    try {
      final response = await _dio.get('/Catalogos/medios-pago');
      return (response.data as List).map((e) => MedioPago.fromJson(e)).toList();
    } on DioException catch (e) {
      final mensaje = e.response?.data is Map
          ? (e.response?.data['mensaje'] ?? 'Error al cargar medios de pago')
          : 'Error de conexión al cargar medios de pago';
      throw Exception(mensaje);
    }
  }
}
