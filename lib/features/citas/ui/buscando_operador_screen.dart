import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/currency_formatter.dart';

/// Argumentos estructurados para pasar el resumen de la solicitud a la pantalla de búsqueda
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

class BuscandoOperadorScreen extends StatefulWidget {
  final BuscandoOperadorArgs args;

  const BuscandoOperadorScreen({super.key, required this.args});

  @override
  State<BuscandoOperadorScreen> createState() => _BuscandoOperadorScreenState();
}

class _BuscandoOperadorScreenState extends State<BuscandoOperadorScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _radarCtrl;

  @override
  void initState() {
    super.initState();
    // Animación fluida tipo radar para indicar búsqueda activa de operadores
    _radarCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
  }

  @override
  void dispose() {
    _radarCtrl.dispose();
    super.dispose();
  }

  String _formatearFecha(DateTime dt) {
    final dia = dt.day.toString().padLeft(2, '0');
    final mes = dt.month.toString().padLeft(2, '0');
    final hora = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$dia/$mes/${dt.year} • $hora:$min';
  }

  @override
  Widget build(BuildContext context) {
    const colorPrimario = Colors.deepOrange;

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
                color: colorPrimario.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'Servicio solicitado',
                style: TextStyle(
                  color: colorPrimario,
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
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. ZONA DE MAPA Y RADAR ANIMADO
              Container(
                height: 240,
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
                    // Ondas expansivas del radar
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
                            color: colorPrimario.withValues(
                              alpha: opacity * 0.25,
                            ),
                            border: Border.all(
                              color: colorPrimario.withValues(
                                alpha: opacity * 0.5,
                              ),
                              width: 2,
                            ),
                          ),
                        );
                      },
                    ),
                    // Marcador central del cliente
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: colorPrimario,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: colorPrimario.withValues(alpha: 0.35),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.person_pin_circle,
                        color: Colors.white,
                        size: 34,
                      ),
                    ),
                    // Etiqueta flotante de estado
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
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colorPrimario,
                              ),
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Buscando operador disponible...',
                              style: TextStyle(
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

              // 2. RESUMEN DE LA SOLICITUD
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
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
                            _formatearFecha(widget.args.fechaProgramada),
                          ),
                          const SizedBox(height: 12),
                          _buildDetalleRow(
                            Icons.location_on_outlined,
                            'Dirección',
                            widget.args.direccion,
                          ),
                          const SizedBox(height: 12),
                          _buildDetalleRow(
                            Icons.account_balance_wallet_outlined,
                            'Pago',
                            widget.args.metodoPago,
                          ),
                          const Divider(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Total a pagar',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                CurrencyFormatter.format(
                                  widget.args.totalPagar,
                                ),
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: colorPrimario,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // 3. SECCIÓN DE OPERADORES DISPONIBLES (Lista reactiva futura)
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.radar_rounded,
                            color: Colors.grey[600],
                            size: 28,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Operadores cercanos',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Notificando a los prestadores disponibles en tu zona. Te avisaremos en cuanto uno acepte.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey[600],
                                  ),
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
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: OutlinedButton(
            onPressed: () => context.go('/home'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
            child: const Text(
              'Ir al inicio (seguir buscando en segundo plano)',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetalleRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: Colors.grey[700]),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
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
