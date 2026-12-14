import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/catalogos_repository.dart';

class HomeData {
  final List<Categoria> categorias;
  final List<Actividad> actividades;

  HomeData({required this.categorias, required this.actividades});
}

final homeDataProvider = FutureProvider.autoDispose<HomeData>((ref) async {
  final repository = ref.read(catalogosRepositoryProvider);

  final categoriasCrudas = await repository.getCategorias();
  final actividadesCrudas = await repository.getActividades();

  // FILTRO: Solo pasamos a la UI lo que esté explícitamente activo
  final categoriasActivas = categoriasCrudas.where((c) => c.activo).toList();
  final actividadesActivas = actividadesCrudas.where((a) => a.activo).toList();

  return HomeData(
    categorias: categoriasActivas,
    actividades: actividadesActivas,
  );
});

/// Proveedor reactivo de medios de pago activos desde la base de datos
final mediosPagoProvider = FutureProvider.autoDispose<List<MedioPago>>((
  ref,
) async {
  final repository = ref.read(catalogosRepositoryProvider);
  return await repository.getMediosPago();
});
