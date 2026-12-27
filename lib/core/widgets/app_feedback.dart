import 'dart:async';

import 'package:flutter/material.dart';

import '../router/app_router.dart';

enum TipoFeedback { exito, error, info }

/// Servicio visual de notificaciones flotantes superiores deslizables (izquierda/derecha).
///
/// Contexto: App Cliente - Mensajes de confirmación, error, cancelación y avisos push en primer plano.
/// Reglas UI/Negocio: Nunca se posiciona sobre la botonera inferior; reemplaza avisos previos para evitar apilamiento.
class AppFeedback {
  static OverlayEntry? _entradaActiva;
  static Timer? _timerCierre;
  static final Set<OverlayEntry> _entradasActivas = <OverlayEntry>{};

  static void error(
    BuildContext context,
    String mensaje, {
    Duration duracion = const Duration(seconds: 5),
  }) {
    mostrar(
      context: context,
      mensaje: mensaje,
      tipo: TipoFeedback.error,
      duracion: duracion,
    );
  }

  static void exito(
    BuildContext context,
    String mensaje, {
    Duration duracion = const Duration(seconds: 3),
  }) {
    mostrar(
      context: context,
      mensaje: mensaje,
      tipo: TipoFeedback.exito,
      duracion: duracion,
    );
  }

  static void info(
    BuildContext context,
    String mensaje, {
    String? accionLabel,
    VoidCallback? onAccion,
    Duration duracion = const Duration(seconds: 4),
  }) {
    mostrar(
      context: context,
      mensaje: mensaje,
      tipo: TipoFeedback.info,
      accionLabel: accionLabel,
      onAccion: onAccion,
      duracion: duracion,
    );
  }

  /// Muestra el aviso en la parte superior usando el Overlay actual o el rootNavigatorKey (útil para FCM).
  static void mostrar({
    BuildContext? context,
    required String mensaje,
    TipoFeedback tipo = TipoFeedback.info,
    String? accionLabel,
    VoidCallback? onAccion,
    Duration duracion = const Duration(seconds: 4),
  }) {
    final overlay = context != null
        ? Overlay.maybeOf(context, rootOverlay: true)
        : rootNavigatorKey.currentState?.overlay;
    if (overlay == null) return;

    cerrarActual();

    late final OverlayEntry entrada;
    entrada = OverlayEntry(
      builder: (_) => _TopToastOverlay(
        mensaje: mensaje,
        tipo: tipo,
        accionLabel: accionLabel,
        onAccion: () {
          _removerEntrada(entrada);
          onAccion?.call();
        },
        onDismiss: () => _removerEntrada(entrada),
      ),
    );

    _entradaActiva = entrada;
    _entradasActivas.add(entrada);
    overlay.insert(entrada);
    _timerCierre = Timer(duracion, () => _removerEntrada(entrada));
  }

  static void cerrarActual() {
    _timerCierre?.cancel();
    _timerCierre = null;
    _entradaActiva = null;

    final pendientes = _entradasActivas.toList();
    _entradasActivas.clear();
    for (final entrada in pendientes) {
      _eliminarSeguro(entrada);
    }
  }

  static void _removerEntrada(OverlayEntry entrada) {
    if (_entradaActiva == entrada) {
      _timerCierre?.cancel();
      _timerCierre = null;
      _entradaActiva = null;
    }
    if (_entradasActivas.remove(entrada)) {
      _eliminarSeguro(entrada);
    }
  }

  static void _eliminarSeguro(OverlayEntry entrada) {
    try {
      entrada.remove();
    } catch (_) {
      // Si el Overlay padre ya se desmontó o la entrada ya fue retirada, se ignora.
    }
  }
}

class _TopToastOverlay extends StatefulWidget {
  final String mensaje;
  final TipoFeedback tipo;
  final String? accionLabel;
  final VoidCallback? onAccion;
  final VoidCallback onDismiss;

  const _TopToastOverlay({
    required this.mensaje,
    required this.tipo,
    required this.onDismiss,
    this.accionLabel,
    this.onAccion,
  });

  @override
  State<_TopToastOverlay> createState() => _TopToastOverlayState();
}

class _TopToastOverlayState extends State<_TopToastOverlay>
    with SingleTickerProviderStateMixin {
  final Key _dismissKey = UniqueKey();
  late final AnimationController _ctrl;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -1.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final (Color fondo, IconData icono) = switch (widget.tipo) {
      TipoFeedback.error => (Colors.red.shade700, Icons.error_outline_rounded),
      TipoFeedback.exito => (Colors.green.shade700, Icons.check_circle_outline),
      TipoFeedback.info => (
        Colors.blueGrey.shade900,
        Icons.notifications_active_outlined,
      ),
    };

    return Positioned(
      top: topPadding + 12,
      left: 16,
      right: 16,
      child: SlideTransition(
        position: _slide,
        child: Dismissible(
          key: _dismissKey,
          direction: DismissDirection.horizontal,
          onDismissed: (_) => widget.onDismiss(),
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: fondo,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.22),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Icon(icono, color: Colors.white, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.mensaje,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (widget.accionLabel != null &&
                      widget.onAccion != null) ...[
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: widget.onAccion,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.amberAccent,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 32),
                      ),
                      child: Text(
                        widget.accionLabel!,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                  IconButton(
                    onPressed: widget.onDismiss,
                    icon: const Icon(
                      Icons.close,
                      color: Colors.white70,
                      size: 18,
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
