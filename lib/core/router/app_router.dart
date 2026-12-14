import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/ui/login_screen.dart';
import '../../features/auth/ui/register_screen.dart';
import '../../features/catalogos/ui/home_screen.dart';
import '../../features/catalogos/ui/actividades_screen.dart';
import '../../features/catalogos/data/catalogos_repository.dart';
import '../../features/citas/ui/solicitar_cita_screen.dart'; // Nueva importación
import '../../features/citas/ui/detalles_direccion_screen.dart';
import '../../features/citas/ui/buscando_operador_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (context, state) {
          final actividad = state.extra as Actividad?;
          return RegisterScreen(actividadPendiente: actividad);
        },
      ),
      GoRoute(path: '/home', builder: (context, state) => const HomeScreen()),
      GoRoute(
        path: '/actividades',
        builder: (context, state) {
          final map = state.extra as Map<String, dynamic>;
          return ActividadesScreen(
            categoria: map['categoria'] as Categoria,
            actividades: map['actividades'] as List<Actividad>,
          );
        },
      ),
      GoRoute(
        path: '/solicitar-cita',
        builder: (context, state) {
          final actividad = state.extra as Actividad;
          return SolicitarCitaScreen(actividad: actividad);
        },
      ),
      GoRoute(
        path: '/detalles-direccion',
        builder: (context, state) => const DetallesDireccionScreen(),
      ),
      GoRoute(
        path: '/buscando-operador',
        builder: (context, state) {
          final args = state.extra as BuscandoOperadorArgs;
          return BuscandoOperadorScreen(args: args);
        },
      ),
    ],
  );
});
