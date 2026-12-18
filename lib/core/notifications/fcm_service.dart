import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/auth_repository.dart';
import '../../features/citas/data/citas_repository.dart';
import '../../features/citas/ui/buscando_operador_screen.dart';
import '../router/app_router.dart';

/// Llave global para mostrar avisos push cuando la app está abierta en primer plano.
final rootScaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Provider del servicio transversal de notificaciones push FCM en App Cliente.
final fcmServiceProvider = Provider<FcmService>((ref) => FcmService(ref));

/// Gestiona permisos, ciclo de vida del token FCM y navegación validada contra el servidor.
///
/// Contexto: App Cliente - Alertas en tiempo real (asignación, llegada UTC y cierre).
/// Reglas UI/Negocio: Nunca confía en datos crudos del push; consulta GET /Citas/{id} antes de navegar.
class FcmService {
  final Ref _ref;
  bool _inicializado = false;
  StreamSubscription<String>? _tokenSub;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _openedSub;

  FcmService(this._ref);

  /// Solicita permisos push, sincroniza el token actual y activa los listeners de FCM.
  Future<void> inicializar() async {
    if (_inicializado) return;
    _inicializado = true;

    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);

      // Suscribir primero a onRegistered para capturar la emisión inicial de register() y futuras rotaciones
      _tokenSub = messaging.onRegistered.listen((token) {
        if (token.isNotEmpty) {
          _ref.read(authRepositoryProvider).registrarDispositivoFcm(token);
        }
      });

      await messaging.register();

      _foregroundSub = FirebaseMessaging.onMessage.listen(
        _manejarMensajeEnPrimerPlano,
      );
      _openedSub = FirebaseMessaging.onMessageOpenedApp.listen(
        _manejarAperturaNotificacion,
      );

      final mensajeInicial = await messaging.getInitialMessage();
      if (mensajeInicial != null) {
        await _manejarAperturaNotificacion(mensajeInicial);
      }
    } catch (_) {
      // No bloquea el arranque si el dispositivo/emulador no tiene Google Play Services
    }
  }

  void _manejarMensajeEnPrimerPlano(RemoteMessage message) {
    final titulo = message.notification?.title ?? 'Actualización de servicio';
    final cuerpo = message.notification?.body ?? '';
    final citaId = int.tryParse((message.data['citaId'] ?? '').toString());

    rootScaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Text(cuerpo.isEmpty ? titulo : '$titulo: $cuerpo'),
        duration: const Duration(seconds: 5),
        action: citaId != null
            ? SnackBarAction(
                label: 'Ver',
                onPressed: () => _abrirCitaValidadaDesdeServidor(citaId),
              )
            : null,
      ),
    );
  }

  Future<void> _manejarAperturaNotificacion(RemoteMessage message) async {
    final citaId = int.tryParse((message.data['citaId'] ?? '').toString());
    if (citaId != null) {
      await _abrirCitaValidadaDesdeServidor(citaId);
    }
  }

  /// Valida el estado vigente en el Backend antes de abrir la pantalla de seguimiento.
  Future<void> _abrirCitaValidadaDesdeServidor(int citaId) async {
    try {
      final cita = await _ref
          .read(citasRepositoryProvider)
          .getDetalleCita(citaId);
      _ref
          .read(appRouterProvider)
          .push(
            '/buscando-operador',
            extra: BuscandoOperadorArgs(
              citaId: cita.citaId,
              nombreServicio: cita.actividadNombre,
              fechaProgramada: cita.fechaProgramadaUtc,
              direccion: cita.direccionServicio,
              metodoPago: cita.medioPagoNombre ?? 'Pendiente',
              totalPagar: cita.precioTotal,
            ),
          );
    } catch (_) {
      _ref.read(appRouterProvider).go('/home');
    }
  }

  void dispose() {
    _tokenSub?.cancel();
    _foregroundSub?.cancel();
    _openedSub?.cancel();
  }
}
