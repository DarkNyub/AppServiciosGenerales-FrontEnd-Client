import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/storage/secure_storage_provider.dart';
import '../data/catalogos_repository.dart';
import '../../../core/widgets/custom_back_button.dart';

class ActividadesScreen extends ConsumerWidget {
  final Categoria categoria;
  final List<Actividad> actividades;

  const ActividadesScreen({
    super.key,
    required this.categoria,
    required this.actividades,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.grey[50],
        elevation: 0,
        leading: const CustomBackButton(),
        title: Text(
          categoria.nombre,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
        ),
        centerTitle: true,
      ),
      body: actividades.isEmpty
          ? const Center(child: Text('No hay servicios disponibles.'))
          : ListView.separated(
              padding: const EdgeInsets.all(20),
              physics: const BouncingScrollPhysics(),
              itemCount: actividades.length,
              separatorBuilder: (_, _) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final actividad = actividades[index];

                return GestureDetector(
                  onTap: () async {
                    // Verificamos si el cliente ya tiene sesión iniciada
                    final token = await ref
                        .read(tokenStorageProvider)
                        .getToken();
                    if (!context.mounted) return;

                    if (token == null || token.isEmpty) {
                      // Invitado -> Lo llevamos al registro pasando la actividad elegida
                      context.push('/register', extra: actividad);
                    } else {
                      // Usuario autenticado -> Pasa directo a solicitar la cita
                      context.push('/solicitar-cita', extra: actividad);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          height: 60,
                          width: 60,
                          decoration: BoxDecoration(
                            color: Colors.orange.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: const Icon(
                            Icons.handyman,
                            color: Colors.orange,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            actividad.nombre,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward_ios,
                          size: 16,
                          color: Colors.grey,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
