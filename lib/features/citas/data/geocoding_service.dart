import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Resultado legible de búsqueda o geocodificación inversa para el usuario final.
class DireccionSugerida {
  final String direccionPrincipal;
  final String zonaLocalidad;
  final String descripcionCompleta;
  final double latitud;
  final double longitud;

  const DireccionSugerida({
    required this.direccionPrincipal,
    required this.zonaLocalidad,
    required this.descripcionCompleta,
    required this.latitud,
    required this.longitud,
  });
}

final geocodingServiceProvider = Provider<GeocodingService>((ref) {
  return GeocodingService();
});

/// Servicio de búsqueda de direcciones y geocodificación inversa usando OpenStreetMap (Nominatim).
///
/// Contexto: App Cliente - Traduce pines del mapa/GPS a direcciones humanas (calle, barrio/localidad) y viceversa.
/// Reglas UI/Negocio: Usa Dio aislado sin JWT (seguridad DIP) y nunca quema localidades (OCP multi-ciudad).
class GeocodingService {
  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: 'https://nominatim.openstreetmap.org',
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 12),
      headers: {
        'User-Agent': 'AppServiciosGeneralesCliente/1.0',
        'Accept-Language': 'es-CO,es;q=0.9',
      },
    ),
  );

  /// Busca las direcciones, barrios o localidades más cercanas al texto dentro de la ciudad activa.
  Future<List<DireccionSugerida>> buscarDirecciones({
    required String texto,
    required String ciudadNombre,
    String paisNombre = 'Colombia',
  }) async {
    final limpio = texto.trim();
    if (limpio.length < 3) return const [];

    final response = await _dio.get(
      '/search',
      queryParameters: {
        'q': '$limpio, $ciudadNombre, $paisNombre',
        'format': 'jsonv2',
        'addressdetails': 1,
        'limit': 5,
      },
    );

    final lista = (response.data as List? ?? const []);
    return lista
        .whereType<Map<String, dynamic>>()
        .map(_mapearDesdeNominatim)
        .toList();
  }

  /// Traduce un punto del mapa (lat/lng) a la dirección y barrio/localidad más cercana.
  Future<DireccionSugerida?> obtenerDireccionCercana({
    required double latitud,
    required double longitud,
  }) async {
    final response = await _dio.get(
      '/reverse',
      queryParameters: {
        'lat': latitud,
        'lon': longitud,
        'format': 'jsonv2',
        'addressdetails': 1,
        'zoom': 18,
      },
    );

    if (response.data is! Map<String, dynamic>) return null;
    final mapa = response.data as Map<String, dynamic>;
    if (mapa.containsKey('error')) return null;

    return _mapearDesdeNominatim(
      mapa,
      latFallback: latitud,
      lngFallback: longitud,
    );
  }

  DireccionSugerida _mapearDesdeNominatim(
    Map<String, dynamic> json, {
    double? latFallback,
    double? lngFallback,
  }) {
    final address = (json['address'] as Map<String, dynamic>?) ?? const {};

    final via =
        (address['road'] ??
                address['pedestrian'] ??
                address['residential'] ??
                address['neighbourhood'] ??
                '')
            .toString()
            .trim();
    final numero = (address['house_number'] ?? '').toString().trim();

    final barrio =
        (address['neighbourhood'] ??
                address['quarter'] ??
                address['residential'] ??
                '')
            .toString()
            .trim();
    final localidad =
        (address['suburb'] ??
                address['city_district'] ??
                address['borough'] ??
                address['county'] ??
                '')
            .toString()
            .trim();

    final partesZona = <String>[
      if (barrio.isNotEmpty) barrio,
      if (localidad.isNotEmpty &&
          localidad.toLowerCase() != barrio.toLowerCase())
        localidad,
    ];
    final zonaTexto = partesZona.join(', ');

    final principal = via.isNotEmpty
        ? (numero.isNotEmpty ? '$via # $numero' : via)
        : (zonaTexto.isNotEmpty
              ? zonaTexto
              : (json['display_name']?.toString().split(',').first.trim() ??
                    'Ubicación cercana seleccionada'));

    final descripcion = [
      principal,
      if (zonaTexto.isNotEmpty && zonaTexto != principal) zonaTexto,
    ].join(' • ');

    return DireccionSugerida(
      direccionPrincipal: principal,
      zonaLocalidad: zonaTexto,
      descripcionCompleta: descripcion,
      latitud: double.tryParse('${json['lat']}') ?? latFallback ?? 0,
      longitud: double.tryParse('${json['lon']}') ?? lngFallback ?? 0,
    );
  }
}
