import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/catalogos_repository.dart';

/// Agrupa categorías, actividades y ciudades activas para la pantalla principal.
class HomeData {
  final List<Categoria> categorias;
  final List<Actividad> actividades;
  final List<Ciudad> ciudades;

  HomeData({
    required this.categorias,
    required this.actividades,
    required this.ciudades,
  });
}

/// Carga en paralelo los catálogos activos de exploración para App Cliente.
///
/// Contexto: App Cliente - HomeScreen.
/// Reglas UI/Negocio: Filtra explícitamente registros activos gobernados desde PostgreSQL.
final homeDataProvider = FutureProvider.autoDispose<HomeData>((ref) async {
  final repository = ref.read(catalogosRepositoryProvider);

  Future<HomeData> cargar() async {
    final (categoriasCrudas, actividadesCrudas, ciudades) = await (
      repository.getCategorias(),
      repository.getActividades(),
      repository.getCiudades(),
    ).wait;

    return HomeData(
      categorias: categoriasCrudas.where((c) => c.activo).toList(),
      actividades: actividadesCrudas.where((a) => a.activo).toList(),
      ciudades: ciudades,
    );
  }

  try {
    return await cargar();
  } catch (_) {
    // 1 reintento silencioso para absorber cold start de Azure / Neon
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    try {
      return await cargar();
    } catch (_) {
      throw Exception(
        'No pudimos cargar los servicios. Verifica tu conexión e intenta de nuevo.',
      );
    }
  }
});

/// Proveedor reactivo de ciudades con cobertura activa.
final ciudadesProvider = FutureProvider.autoDispose<List<Ciudad>>((ref) async {
  final repository = ref.read(catalogosRepositoryProvider);
  return await repository.getCiudades();
});

/// Proveedor reactivo de medios de pago activos desde la base de datos.
final mediosPagoProvider = FutureProvider.autoDispose<List<MedioPago>>((
  ref,
) async {
  final repository = ref.read(catalogosRepositoryProvider);
  return await repository.getMediosPago();
});

/// Obtiene los parámetros públicos operativos y listas de UI desde PostgreSQL (Cero Hardcode).
final parametrosPublicosProvider =
    FutureProvider.autoDispose<ParametrosPublicos>((ref) async {
      final repository = ref.read(catalogosRepositoryProvider);
      return await repository.getParametrosPublicos();
    });

/// Obtiene los campos dinámicos activos de la etapa Solicitud para una Actividad.
final camposSolicitudActividadProvider = FutureProvider.autoDispose
    .family<List<CampoActividad>, int>((ref, actividadId) async {
      final repository = ref.read(catalogosRepositoryProvider);
      return await repository.getCamposSolicitudActividad(actividadId);
    });
