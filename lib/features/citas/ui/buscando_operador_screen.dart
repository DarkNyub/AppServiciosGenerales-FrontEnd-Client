import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/currency_formatter.dart';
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

/// Pantalla de seguimiento en vivo del estado de una Cita y asignación del prestador.
///
/// Contexto: App Cliente - Monitoreo tras solicitar un servicio o al abrirlo desde Actividad.
/// Reglas UI/Negocio: Consulta estado oficial en GET /Citas/{id} y detiene el sondeo al cerrar o finalizar.
class BuscandoOperadorScreen extends ConsumerStatefulWidget {
  final BuscandoOperadorArgs args;

  const BuscandoOperadorScreen({super.key, required this.args});

  @override
  ConsumerState<BuscandoOperadorScreen> createState() =>
      _BuscandoOperadorScreenState();
}

class _BuscandoOperadorScreenState extends ConsumerState<BuscandoOperadorScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _radarCtrl;
  Timer? _pollingTimer;
  CitaCliente? _citaActual;
  bool _consultando = false;
  bool _cancelando = false;

  @override
  void initState() {
    super.initState();
    _radarCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();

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
    _pollingTimer?.cancel();
    _radarCtrl.dispose();
    super.dispose();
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Servicio cancelado correctamente.')),
      );
      await _consultarEstadoActual();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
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

  ({String etiqueta, String descripcion, Color color, IconData icono})
  _infoVisualPorEstado(String estado) {
    switch (estado) {
      case 'Asignada':
        return (
          etiqueta: 'Operador asignado',
          descripcion:
              'Un prestador aceptó tu solicitud y se prepara para asistirte.',
          color: Colors.blue,
          icono: Icons.verified_user_rounded,
        );
      case 'EnCamino':
        return (
          etiqueta: 'Operador en camino',
          descripcion: 'Tu prestador ya salió hacia la dirección del servicio.',
          color: Colors.deepOrange,
          icono: Icons.directions_run_rounded,
        );
      case 'Finalizada':
        return (
          etiqueta: 'Servicio finalizado',
          descripcion: 'El servicio fue completado satisfactoriamente.',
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
          etiqueta: 'Buscando operador',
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

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: visual.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                visual.etiqueta,
                style: TextStyle(
                  color: visual.color,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const Spacer(),
            if (widget.args.citaId != null)
              Text(
                'Cita #${widget.args.citaId}',
                style: TextStyle(
                  color: Colors.grey[700],
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        actions: [
          if (widget.args.citaId != null)
            IconButton(
              tooltip: 'Actualizar estado',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _consultando ? null : _consultarEstadoActual,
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
                height: 220,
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
                    // 2. TARJETA DE OPERADOR ASIGNADO (si ya aceptó) O MENSAJE DE ESTADO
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

                    // 3. RESUMEN DE LA SOLICITUD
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
