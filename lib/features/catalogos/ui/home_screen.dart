import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../citas/ui/actividad_citas_tab.dart';
import '../data/catalogos_repository.dart';
import '../providers/catalogos_provider.dart';

/// Pantalla principal con navegación entre Explorar servicios y Actividad en vivo.
///
/// Contexto: App Cliente - Inicio de navegación y seguimiento de servicios.
/// Reglas UI/Negocio: Renderiza imágenes desde ImagenUrl del catálogo y refleja ciudades y citas activas desde BD.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final homeDataAsync = ref.watch(homeDataProvider);

    return Scaffold(
      backgroundColor: Colors.grey[50],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          if (index == 2) {
            context.push('/login');
            return;
          }
          setState(() => _selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_filled),
            label: 'Explorar',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long),
            label: 'Actividad',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Mi cuenta',
          ),
        ],
      ),
      body: SafeArea(
        child: _selectedIndex == 1
            ? const ActividadCitasTab()
            : homeDataAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, stack) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Error: $err', textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () => ref.invalidate(homeDataProvider),
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  ),
                ),
                data: (data) => _buildVanguardUI(
                  context,
                  data.categorias,
                  data.actividades,
                  data.ciudades,
                ),
              ),
      ),
    );
  }

  Widget _buildVanguardUI(
    BuildContext context,
    List<Categoria> categorias,
    List<Actividad> actividades,
    List<Ciudad> ciudades,
  ) {
    final textoCobertura = ciudades.isEmpty
        ? 'Sin cobertura activa'
        : ciudades.length == 1
        ? 'Cobertura: ${ciudades.first.nombre}'
        : 'Cobertura: ${ciudades.length} ciudades activas';

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '¡Hola!',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.location_on_rounded,
                            size: 15,
                            color: Colors.blue,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            textoCobertura,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.blue[900],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.search, color: Colors.black87),
                      SizedBox(width: 12),
                      Text(
                        '¿Qué servicio necesitas?',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 30),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              childAspectRatio: 0.9,
            ),
            delegate: SliverChildBuilderDelegate((context, index) {
              final categoria = categorias[index];
              return _CategoriaCard(
                categoria: categoria,
                onTap: () {
                  context.push(
                    '/actividades',
                    extra: {
                      'categoria': categoria,
                      'actividades': actividades
                          .where((a) => a.categoriaId == categoria.id)
                          .toList(),
                    },
                  );
                },
              );
            }, childCount: categorias.length),
          ),
        ),
      ],
    );
  }
}

class _CategoriaCard extends StatelessWidget {
  final Categoria categoria;
  final VoidCallback onTap;

  const _CategoriaCard({required this.categoria, required this.onTap});

  Widget _fallbackIcon() {
    return Container(
      height: 76,
      width: 76,
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.1),
        shape: BoxShape.circle,
      ),
      child: const Icon(
        Icons.medical_services_outlined,
        size: 36,
        color: Colors.blue,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tieneImagen =
        categoria.imagenUrl != null && categoria.imagenUrl!.trim().isNotEmpty;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (tieneImagen)
              ClipOval(
                child: Image.network(
                  categoria.imagenUrl!.trim(),
                  height: 76,
                  width: 76,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => _fallbackIcon(),
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return Container(
                      height: 76,
                      width: 76,
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        shape: BoxShape.circle,
                      ),
                      child: const Padding(
                        padding: EdgeInsets.all(22),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    );
                  },
                ),
              )
            else
              _fallbackIcon(),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10.0),
              child: Text(
                categoria.nombre,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
