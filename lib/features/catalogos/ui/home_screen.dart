import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/catalogos_provider.dart';
import '../data/catalogos_repository.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeDataAsync = ref.watch(homeDataProvider);

    return Scaffold(
      backgroundColor:
          Colors.grey[50], // Fondo blanco/gris muy claro típico de estas apps
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        onDestinationSelected: (index) {
          if (index == 2) {
            context.push('/login'); // Botón de cuenta pide login temporalmente
          }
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
        child: homeDataAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, stack) => Center(child: Text('Error: $err')),
          data: (data) =>
              _buildVanguardUI(context, data.categorias, data.actividades),
        ),
      ),
    );
  }

  Widget _buildVanguardUI(
    BuildContext context,
    List<Categoria> categorias,
    List<Actividad> actividades,
  ) {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(), // Efecto de rebote suave (smooth)
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '¡Hola!',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 20),
                // Barra simulada de "¿A dónde vamos?" típica de Yango/Uber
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
              childAspectRatio:
                  0.9, // Hace las tarjetas un poco más altas que anchas
            ),
            delegate: SliverChildBuilderDelegate((context, index) {
              final categoria = categorias[index];
              return _CategoriaCard(
                categoria: categoria,
                onTap: () {
                  // Navegamos a la pantalla de actividades pasando el objeto (extra)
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

// Tarjeta Individual de Categoría
class _CategoriaCard extends StatelessWidget {
  final Categoria categoria;
  final VoidCallback onTap;

  const _CategoriaCard({required this.categoria, required this.onTap});

  @override
  Widget build(BuildContext context) {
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
            // Simulación de imagen que luego cargará el admin
            Container(
              height: 70,
              width: 70,
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.cleaning_services_rounded,
                size: 35,
                color: Colors.blue,
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Text(
                categoria.nombre,
                textAlign: TextAlign.center,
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
