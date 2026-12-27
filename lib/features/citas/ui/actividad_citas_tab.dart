import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/storage/secure_storage_provider.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/app_feedback.dart';
import '../data/citas_repository.dart';
import 'buscando_operador_screen.dart';

/// Vista de historial y servicios activos del cliente integrada en la pestaña Actividad.
///
/// Contexto: App Cliente - Seguimiento y gestión de cancelación puntual o recurrente.
/// Reglas UI/Negocio: Consulta GET /Citas/mis-citas solo con sesión activa, usa avisos superiores `AppFeedback` y delega cancelaciones al Backend.
class ActividadCitasTab extends ConsumerStatefulWidget {
  const ActividadCitasTab({super.key});

  @override
  ConsumerState<ActividadCitasTab> createState() => _ActividadCitasTabState();
}

class _ActividadCitasTabState extends ConsumerState<ActividadCitasTab> {
  bool _cargando = true;
  bool _autenticado = false;
  String? _error;
  List<CitaCliente> _citas = const [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_cargarCitas);
  }

  Future<void> _cargarCitas() async {
    if (!mounted) return;
    setState(() {
      _cargando = true;
      _error = null;
    });

    final token = await ref.read(tokenStorageProvider).getToken();
    if (!mounted) return;

    if (token == null || token.isEmpty) {
      setState(() {
        _autenticado = false;
        _cargando = false;
        _citas = const [];
      });
      return;
    }

    try {
      final lista = await ref.read(citasRepositoryProvider).getMisCitas();
      if (!mounted) return;
      setState(() {
        _autenticado = true;
        _citas = lista;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _autenticado = true;
        _cargando = false;
        _error = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  Future<void> _cancelarCita(CitaCliente cita) async {
    final esRecurrente = cita.grupoRecurrenciaId != null;

    final opcion = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancelar servicio'),
        content: Text(
          esRecurrente
              ? 'Este servicio hace parte de una serie recurrente. ¿Qué deseas cancelar?'
              : '¿Confirmas la cancelación de este servicio?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Volver'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.of(ctx).pop('puntual'),
            child: Text(esRecurrente ? 'Solo este servicio' : 'Sí, cancelar'),
          ),
          if (esRecurrente)
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop('subsecuentes'),
              child: const Text('Este y siguientes'),
            ),
        ],
      ),
    );

    if (opcion == null || !mounted) return;

    try {
      final cant = await ref
          .read(citasRepositoryProvider)
          .cancelarCita(
            citaId: cita.citaId,
            cancelarSubsecuentes: opcion == 'subsecuentes',
          );
      if (!mounted) return;
      AppFeedback.exito(
        context,
        cant == 1
            ? 'Servicio cancelado correctamente.'
            : 'Se cancelaron $cant servicios de la serie.',
      );
      await _cargarCitas();
    } catch (e) {
      if (!mounted) return;
      AppFeedback.error(context, e.toString().replaceAll('Exception: ', ''));
    }
  }

  String _formatearFechaLocal(DateTime utc) {
    final local = utc.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    final h = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$d/$m/${local.year} • $h:$min';
  }

  Color _colorPorEstado(String estado) {
    switch (estado) {
      case 'Pendiente':
        return Colors.orange;
      case 'Asignada':
        return Colors.blue;
      case 'EnCamino':
        return Colors.deepOrange;
      case 'EnSitio':
        return Colors.amber.shade800;
      case 'EnCurso':
        return Colors.teal;
      case 'Finalizada':
        return Colors.green;
      case 'Cancelada':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _etiquetaEstado(String estado) {
    switch (estado) {
      case 'Pendiente':
        return 'Buscando prestador';
      case 'Asignada':
        return 'Asignado';
      case 'EnCamino':
        return 'En camino';
      case 'EnSitio':
        return 'En el sitio';
      case 'EnCurso':
        return 'En curso';
      case 'Finalizada':
        return 'Finalizado';
      case 'Cancelada':
        return 'Cancelado';
      default:
        return estado;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) {
      return const Center(child: CircularProgressIndicator());
    }

    if (!_autenticado) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.receipt_long_outlined,
                size: 56,
                color: Colors.grey,
              ),
              const SizedBox(height: 14),
              const Text(
                'Inicia sesión para ver el estado de tus servicios.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.push('/login'),
                child: const Text('Iniciar sesión'),
              ),
            ],
          ),
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () {
                  AppFeedback.cerrarActual();
                  _cargarCitas();
                },
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
          child: Row(
            children: [
              const Text(
                'Mi actividad',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Actualizar',
                icon: const Icon(Icons.refresh_rounded),
                onPressed: _cargarCitas,
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _cargarCitas,
            child: _citas.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 80),
                      Icon(
                        Icons.event_note_outlined,
                        size: 52,
                        color: Colors.grey,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Aún no has solicitado ningún servicio.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                    itemCount: _citas.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final cita = _citas[index];
                      final color = _colorPorEstado(cita.estado);

                      return InkWell(
                        onTap: () => context.push(
                          '/buscando-operador',
                          extra: BuscandoOperadorArgs(
                            citaId: cita.citaId,
                            nombreServicio: cita.actividadNombre,
                            fechaProgramada: cita.fechaProgramadaUtc,
                            direccion: cita.direccionServicio,
                            metodoPago: cita.medioPagoNombre ?? 'Pago digital',
                            totalPagar: cita.precioTotal,
                          ),
                        ),
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: color.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Text(
                                      _etiquetaEstado(cita.estado),
                                      style: TextStyle(
                                        color: color,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  if (cita.indiceRecurrencia != null) ...[
                                    const SizedBox(width: 8),
                                    Text(
                                      'Recurrente',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.blue[800],
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                  const Spacer(),
                                  Text(
                                    CurrencyFormatter.format(cita.precioTotal),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                cita.actividadNombre,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15.5,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _formatearFechaLocal(cita.fechaProgramadaUtc),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey[700],
                                ),
                              ),
                              if (cita.operadorNombre != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Prestador: ${cita.operadorNombre}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.blue[800],
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                              if (cita.estado == 'EnSitio') ...[
                                const SizedBox(height: 6),
                                Text(
                                  '¡Prestador en sitio! Toca aquí para confirmar llegada.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: Colors.amber[900],
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                              if (cita.estado == 'Finalizada' &&
                                  !cita.yaCalificadaPorUsuario) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'Pendiente por calificar • Toca para opinar',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: Colors.green[800],
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                              if (cita.esCancelable) ...[
                                const SizedBox(height: 8),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: () => _cancelarCita(cita),
                                    child: const Text(
                                      'Cancelar',
                                      style: TextStyle(color: Colors.red),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}
