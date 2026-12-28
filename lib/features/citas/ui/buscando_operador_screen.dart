import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/app_feedback.dart';
import '../data/citas_repository.dart';

/// Argumentos estructurados para pasar el resumen de la solicitud a la pantalla de seguimiento.
class BuscandoOperadorArgs {
  final int? citaId;
  final String nombreServicio;
  final DateTime fechaProgramada;
  final String direccion;
  final String metodoPago;
  final int totalPagar;

  const BuscandoOperadorArgs({
    this.citaId,
    required this.nombreServicio,
    required this.fechaProgramada,
    required this.direccion,
    required this.metodoPago,
    required this.totalPagar,
  });
}

/// Pantalla de seguimiento en vivo del ciclo de vida de una Cita, pago anticipado, confirmación UTC y calificación.
///
/// Contexto: App Cliente - Monitoreo tras solicitar un servicio o al abrirlo desde Actividad.
/// Reglas UI/Negocio: Consulta estado oficial en GET /Citas/{id}, usa avisos superiores `AppFeedback` y aísla el ciclo de vida del diálogo de calificación.
class BuscandoOperadorScreen extends ConsumerStatefulWidget {
  final BuscandoOperadorArgs args;

  const BuscandoOperadorScreen({super.key, required this.args});

  @override
  ConsumerState<BuscandoOperadorScreen> createState() =>
      _BuscandoOperadorScreenState();
}

class _BuscandoOperadorScreenState extends ConsumerState<BuscandoOperadorScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _radarCtrl;
  Timer? _pollingTimer;
  Timer? _tickTimer;
  CitaCliente? _citaActual;
  bool _consultando = false;
  bool _confirmandoLlegada = false;
  bool _cancelando = false;
  bool _calificando = false;
  bool _reconciliacionDisparada = false;
  bool _abriendoPago = false;
  bool _esperandoRetornoPago = false;
  bool _verificandoPago = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _radarCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();

    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _citaActual?.estado == 'EnSitio') {
        setState(() {});
      }
    });

    if (widget.args.citaId != null) {
      Future.microtask(_consultarEstadoActual);
      _pollingTimer = Timer.periodic(
        const Duration(seconds: 6),
        (_) => _consultarEstadoActual(),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollingTimer?.cancel();
    _tickTimer?.cancel();
    _radarCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _esperandoRetornoPago &&
        mounted) {
      _esperandoRetornoPago = false;
      _verificarPagoEnServidor(silencioso: true);
    }
  }

  Future<void> _consultarEstadoActual() async {
    final id = widget.args.citaId;
    if (id == null || _consultando || !mounted) return;

    setState(() => _consultando = true);
    try {
      final detalle = await ref
          .read(citasRepositoryProvider)
          .getDetalleCita(id);
      if (!mounted) return;

      setState(() {
        _citaActual = detalle;
        _consultando = false;
      });

      if (detalle.estado == 'Finalizada' || detalle.estado == 'Cancelada') {
        _pollingTimer?.cancel();
        _radarCtrl.stop();
      }
    } catch (_) {
      if (mounted) {
        setState(() => _consultando = false);
      }
    }
  }

  Future<void> _confirmarLlegada() async {
    final id = widget.args.citaId;
    if (id == null) return;

    setState(() => _confirmandoLlegada = true);
    try {
      final mensaje = await ref
          .read(citasRepositoryProvider)
          .confirmarLlegada(id);
      if (!mounted) return;
      AppFeedback.exito(context, mensaje);
      await _consultarEstadoActual();
    } catch (e) {
      if (!mounted) return;
      AppFeedback.error(context, e.toString().replaceAll('Exception: ', ''));
      await _consultarEstadoActual();
    } finally {
      if (mounted) {
        setState(() => _confirmandoLlegada = false);
      }
    }
  }

  Future<void> _iniciarPagoMercadoPago() async {
    final id = widget.args.citaId;
    if (id == null) return;

    setState(() => _abriendoPago = true);
    try {
      final checkout = await ref
          .read(citasRepositoryProvider)
          .crearCheckoutCita(id);
      if (!mounted) return;

      if (checkout.yaPagado) {
        AppFeedback.exito(context, checkout.mensaje);
        await _consultarEstadoActual();
        return;
      }

      final url = checkout.urlCheckout;
      if (url == null || url.isEmpty) {
        throw Exception('El servidor no devolvió una URL de pago válida.');
      }

      final uri = Uri.parse(url);
      final abierto = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (abierto) {
        _esperandoRetornoPago = true;
      } else if (mounted) {
        await Clipboard.setData(ClipboardData(text: url));
        if (!mounted) return;
        AppFeedback.info(
          context,
          'No se pudo abrir el navegador. Enlace de pago copiado al portapapeles.',
        );
      }
    } catch (e) {
      if (!mounted) return;
      AppFeedback.error(context, e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _abriendoPago = false);
      }
    }
  }

  Future<void> _verificarPagoEnServidor({bool silencioso = false}) async {
    final id = widget.args.citaId;
    if (id == null || _verificandoPago || !mounted) return;

    setState(() => _verificandoPago = true);
    try {
      final estadoPago = await ref
          .read(citasRepositoryProvider)
          .verificarPagoCita(id);
      if (!mounted) return;

      await _consultarEstadoActual();
      if (!mounted) return;

      if (estadoPago.pagoConfirmado) {
        AppFeedback.exito(
          context,
          '¡Pago confirmado! Tu servicio quedó cubierto al 100 %.',
        );
      } else if (!silencioso) {
        final rechazado =
            (estadoPago.estadoPago ?? '').toLowerCase() == 'rechazado';
        AppFeedback.info(
          context,
          rechazado
              ? 'El pago fue rechazado por la pasarela. Puedes intentarlo nuevamente.'
              : 'Tu pago aún aparece en verificación. Si acabas de pagar, intenta de nuevo en unos segundos.',
        );
      }
    } catch (e) {
      if (!mounted || silencioso) return;
      AppFeedback.error(context, e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _verificandoPago = false);
      }
    }
  }

  Future<void> _abrirDialogoCalificacion() async {
    final id = widget.args.citaId;
    if (id == null) return;

    final resultado = await showDialog<({int puntaje, String comentario})>(
      context: context,
      builder: (_) => const _CalificarServicioDialog(),
    );

    if (resultado == null || !mounted) return;

    setState(() => _calificando = true);
    try {
      final mensaje = await ref
          .read(citasRepositoryProvider)
          .calificarCita(
            citaId: id,
            puntaje: resultado.puntaje,
            comentario: resultado.comentario,
          );
      if (!mounted) return;
      AppFeedback.exito(context, mensaje);
      await _consultarEstadoActual();
    } catch (e) {
      if (!mounted) return;
      AppFeedback.error(context, e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _calificando = false);
      }
    }
  }

  Future<void> _cancelarSolicitud() async {
    final id = widget.args.citaId;
    if (id == null) return;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancelar servicio'),
        content: const Text('¿Deseas cancelar esta solicitud de servicio?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sí, cancelar'),
          ),
        ],
      ),
    );

    if (confirmar != true || !mounted) return;

    setState(() => _cancelando = true);
    try {
      await ref.read(citasRepositoryProvider).cancelarCita(citaId: id);
      if (!mounted) return;
      AppFeedback.exito(context, 'Servicio cancelado correctamente.');
      await _consultarEstadoActual();
    } catch (e) {
      if (!mounted) return;
      AppFeedback.error(context, e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _cancelando = false);
      }
    }
  }

  String _formatearFecha(DateTime dt) {
    final local = dt.toLocal();
    final dia = local.day.toString().padLeft(2, '0');
    final mes = local.month.toString().padLeft(2, '0');
    final hora = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$dia/$mes/${local.year} • $hora:$min';
  }

  String _formatearCuentaRegresiva(Duration restante) {
    if (restante.isNegative) return '00:00';
    final min = restante.inMinutes.toString().padLeft(2, '0');
    final seg = (restante.inSeconds % 60).toString().padLeft(2, '0');
    return '$min:$seg';
  }

  ({String etiqueta, String descripcion, Color color, IconData icono})
  _infoVisualPorEstado(String estado) {
    switch (estado) {
      case 'Asignada':
        return (
          etiqueta: 'Prestador asignado',
          descripcion:
              'Un prestador aceptó tu solicitud y se prepara para asistirte.',
          color: Colors.blue,
          icono: Icons.verified_user_rounded,
        );
      case 'EnCamino':
        return (
          etiqueta: 'Prestador en camino',
          descripcion: 'Tu prestador ya salió hacia la dirección del servicio.',
          color: Colors.deepOrange,
          icono: Icons.directions_run_rounded,
        );
      case 'EnSitio':
        return (
          etiqueta: 'Prestador en el sitio',
          descripcion: 'Tu prestador reportó su llegada. Confirma antes de que venza el tiempo para iniciar el servicio.',
          color: Colors.amber.shade800,
          icono: Icons.where_to_vote_rounded,
        );
      case 'EnCurso':
        return (
          etiqueta: 'Servicio en curso',
          descripcion: 'Llegada confirmada. Tu servicio se está prestando en este momento.',
          color: Colors.teal,
          icono: Icons.medical_services_rounded,
        );
      case 'Finalizada':
        return (
          etiqueta: 'Servicio finalizado',
          descripcion: 'El servicio fue completado satisfactoriamente. ¡Gracias por confiar en nosotros!',
          color: Colors.green,
          icono: Icons.check_circle_rounded,
        );
      case 'Cancelada':
        return (
          etiqueta: 'Servicio cancelado',
          descripcion: 'Esta solicitud fue cancelada y ya no está activa.',
          color: Colors.red,
          icono: Icons.cancel_rounded,
        );
      default:
        return (
          etiqueta: 'Buscando prestador',
          descripcion: 'Notificando a los prestadores disponibles en tu zona. Te avisaremos en cuanto uno acepte.',
          color: Colors.deepOrange,
          icono: Icons.person_pin_circle,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final estado = _citaActual?.estado ?? 'Pendiente';
    final visual = _infoVisualPorEstado(estado);
    final esBuscando = estado == 'Pendiente';
    final esCancelable = estado == 'Pendiente' || estado == 'Asignada';
    final fechaMostrar =
        _citaActual?.fechaProgramadaUtc ?? widget.args.fechaProgramada;
    final totalMostrar = _citaActual?.precioTotal ?? widget.args.totalPagar;
    final direccionMostrar =
        _citaActual?.direccionServicio ?? widget.args.direccion;
    final pagoMostrar = _citaActual?.medioPagoNombre ?? widget.args.metodoPago;

    final limiteUtc = _citaActual?.fechaLimiteConfirmacionUtc;
    if (estado == 'EnSitio' && limiteUtc != null) {
      final restante = limiteUtc.difference(DateTime.now().toUtc());
      if (restante.isNegative && !_reconciliacionDisparada) {
        _reconciliacionDisparada = true;
        Future.microtask(_consultarEstadoActual);
      }
    } else {
      _reconciliacionDisparada = false;
    }

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: visual.color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            visual.etiqueta,
            style: TextStyle(
              color: visual.color,
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        actions: [
          if (widget.args.citaId != null)
            IconButton(
              tooltip: 'Actualizar estado',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _consultando
                  ? null
                  : () {
                      AppFeedback.cerrarActual();
                      _consultarEstadoActual();
                    },
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. ZONA DE RADAR / ESTADO EN VIVO
              Container(
                height: 210,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.blueGrey[50],
                  border: Border(
                    bottom: BorderSide(color: Colors.grey.shade200),
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (esBuscando)
                      AnimatedBuilder(
                        animation: _radarCtrl,
                        builder: (context, child) {
                          final size = 70 + (_radarCtrl.value * 140);
                          final opacity = (1.0 - _radarCtrl.value).clamp(
                            0.0,
                            1.0,
                          );
                          return Container(
                            width: size,
                            height: size,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: visual.color.withValues(
                                alpha: opacity * 0.25,
                              ),
                              border: Border.all(
                                color: visual.color.withValues(
                                  alpha: opacity * 0.5,
                                ),
                                width: 2,
                              ),
                            ),
                          );
                        },
                      ),
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: visual.color,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: visual.color.withValues(alpha: 0.35),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                      child: Icon(visual.icono, color: Colors.white, size: 34),
                    ),
                    Positioned(
                      bottom: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (esBuscando || _consultando) ...[
                              SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: visual.color,
                                ),
                              ),
                              const SizedBox(width: 10),
                            ],
                            Text(
                              visual.etiqueta,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 2. BANNER URGENTE DE CONFIRMACIÓN DE LLEGADA (VENTANA UTC)
                    if (estado == 'EnSitio' && limiteUtc != null) ...[
                      Container(
                        padding: const EdgeInsets.all(18),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.amber.shade400,
                            width: 1.5,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.timer_outlined,
                                  color: Colors.amber[900],
                                  size: 26,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Tiempo para confirmar: ${_formatearCuentaRegresiva(limiteUtc.difference(DateTime.now().toUtc()))}',
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.amber[900],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Tu prestador ya está en el sitio. Confirma su llegada para iniciar el servicio; si el tiempo vence, se cancelará con retención según política.',
                              style: TextStyle(fontSize: 13),
                            ),
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              onPressed: _confirmandoLlegada
                                  ? null
                                  : _confirmarLlegada,
                              icon: _confirmandoLlegada
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.check_circle_outline),
                              label: const Text('Confirmar llegada ahora'),
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.green[700],
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // 3. DETALLE DE PENALIZACIÓN / REEMBOLSO SI VENCIÓ LA VENTANA
                    if (estado == 'Cancelada' &&
                        _citaActual?.motivoCancelacion ==
                            'NO_CONFIRMACION_LLEGADA') ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Cancelada por vencimiento de confirmación',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.red,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Retención aplicada: ${CurrencyFormatter.format(_citaActual!.montoPenalizacion)}\nReembolso correspondiente: ${CurrencyFormatter.format(_citaActual!.montoReembolso)}',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // 3B. ESTADO DE PAGO ANTICIPADO / CHECKOUT MERCADOPAGO
                    if (widget.args.citaId != null &&
                        estado != 'Cancelada' &&
                        estado != 'Finalizada') ...[
                      if (_citaActual?.pagoConfirmado ?? false)
                        Container(
                          padding: const EdgeInsets.all(14),
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.verified_rounded,
                                color: Colors.green[700],
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Text(
                                  'Pago 100 % confirmado por la pasarela.',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(16),
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: Colors.blue.withValues(alpha: 0.07),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: Colors.blue.shade200),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Row(
                                children: [
                                  Icon(
                                    Icons.credit_card_rounded,
                                    color: Colors.blue,
                                    size: 22,
                                  ),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Pago pendiente de confirmación',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Completa el pago seguro de ${CurrencyFormatter.format(totalMostrar)} para confirmar tu servicio.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.grey[700],
                                ),
                              ),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: (_abriendoPago || _verificandoPago)
                                    ? null
                                    : _iniciarPagoMercadoPago,
                                icon: _abriendoPago
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.lock_outline_rounded),
                                label: const Text('Pagar ahora'),
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                onPressed: (_verificandoPago || _abriendoPago)
                                    ? null
                                    : () => _verificarPagoEnServidor(
                                        silencioso: false,
                                      ),
                                icon: _verificandoPago
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.sync_rounded, size: 18),
                                label: Text(
                                  _verificandoPago
                                      ? 'Verificando pago...'
                                      : 'Ya pagué, verificar estado',
                                ),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],

                    // 4. TARJETA DE OPERADOR ASIGNADO O MENSAJE DE ESTADO
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: _citaActual?.operadorNombre != null
                          ? Row(
                              children: [
                                CircleAvatar(
                                  radius: 24,
                                  backgroundColor: visual.color.withValues(
                                    alpha: 0.12,
                                  ),
                                  child: Icon(
                                    Icons.person_rounded,
                                    color: visual.color,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _citaActual!.operadorNombre!,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15.5,
                                        ),
                                      ),
                                      if (_citaActual!.operadorTelefono !=
                                              null &&
                                          _citaActual!
                                              .operadorTelefono!
                                              .isNotEmpty)
                                        Text(
                                          'Tel: ${_citaActual!.operadorTelefono!}',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: Colors.grey[700],
                                          ),
                                        ),
                                      const SizedBox(height: 2),
                                      Text(
                                        visual.descripcion,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                Icon(
                                  Icons.radar_rounded,
                                  color: Colors.grey[600],
                                  size: 28,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                    visual.descripcion,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey[700],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                    const SizedBox(height: 16),

                    // 5. CONFIRMACIÓN DE CALIFICACIÓN SI YA FUE ENVIADA
                    if (estado == 'Finalizada' &&
                        (_citaActual?.yaCalificadaPorUsuario ?? false)) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.green.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.star_rounded, color: Colors.green[700]),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Text(
                                '¡Gracias! Ya registraste tu calificación para este servicio.',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // 6. RESUMEN DE LA SOLICITUD
                    Container(
                      padding: const EdgeInsets.all(18),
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Resumen de tu solicitud',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Divider(height: 24),
                          _buildDetalleRow(
                            Icons.handyman_outlined,
                            'Servicio',
                            widget.args.nombreServicio,
                          ),
                          const SizedBox(height: 12),
                          _buildDetalleRow(
                            Icons.access_time_rounded,
                            'Hora programada',
                            _formatearFecha(fechaMostrar),
                          ),
                          const SizedBox(height: 12),
                          _buildDetalleRow(
                            Icons.location_on_outlined,
                            'Dirección',
                            direccionMostrar,
                          ),
                          const SizedBox(height: 12),
                          _buildDetalleRow(
                            Icons.account_balance_wallet_outlined,
                            'Pago',
                            pagoMostrar,
                          ),
                          const Divider(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Total oficial',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                CurrencyFormatter.format(totalMostrar),
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: visual.color,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (estado == 'Finalizada' &&
                  widget.args.citaId != null &&
                  !(_citaActual?.yaCalificadaPorUsuario ?? true)) ...[
                FilledButton.icon(
                  onPressed: _calificando ? null : _abrirDialogoCalificacion,
                  icon: const Icon(Icons.star_outline_rounded),
                  label: Text(
                    _calificando ? 'Enviando...' : 'Calificar al prestador',
                  ),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (esCancelable && widget.args.citaId != null) ...[
                TextButton(
                  onPressed: _cancelando ? null : _cancelarSolicitud,
                  child: Text(
                    _cancelando ? 'Cancelando...' : 'Cancelar solicitud',
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
                const SizedBox(height: 6),
              ],
              OutlinedButton(
                onPressed: () => context.go('/home'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                child: const Text(
                  'Ir al inicio',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetalleRow(IconData icono, String titulo, String valor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icono, size: 20, color: Colors.black54),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
              const SizedBox(height: 2),
              Text(
                valor,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Diálogo encapsulado para calificar el servicio con ciclo de vida propio del TextEditingController (SRP).
class _CalificarServicioDialog extends StatefulWidget {
  const _CalificarServicioDialog();

  @override
  State<_CalificarServicioDialog> createState() =>
      _CalificarServicioDialogState();
}

class _CalificarServicioDialogState extends State<_CalificarServicioDialog> {
  int _puntaje = 5;
  late final TextEditingController _comentarioCtrl;

  @override
  void initState() {
    super.initState();
    _comentarioCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _comentarioCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Calificar el servicio'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('¿Cómo calificas la atención del prestador?'),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (i) {
                final estrella = i + 1;
                return IconButton(
                  icon: Icon(
                    estrella <= _puntaje
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    color: Colors.amber,
                    size: 32,
                  ),
                  onPressed: () => setState(() => _puntaje = estrella),
                );
              }),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _comentarioCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Cuéntanos tu experiencia (opcional)...',
                filled: true,
                fillColor: Colors.grey[100],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            FocusScope.of(context).unfocus();
            Navigator.of(context).pop();
          },
          child: const Text('Ahora no'),
        ),
        FilledButton(
          onPressed: () {
            FocusScope.of(context).unfocus();
            Navigator.of(
              context,
            ).pop((puntaje: _puntaje, comentario: _comentarioCtrl.text.trim()));
          },
          child: const Text('Enviar calificación'),
        ),
      ],
    );
  }
}
