import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../catalogos/data/catalogos_repository.dart';
import '../../catalogos/providers/catalogos_provider.dart';
import '../providers/citas_provider.dart';
import 'buscando_operador_screen.dart';

/// Pantalla de configuración, cotización oficial en servidor y solicitud de una Cita.
///
/// Contexto: App Cliente - Confirmación previa al pago/emparejamiento.
/// Reglas UI/Negocio: Autoselecciona ciudad única (Bogotá D.C. en MVP) y muestra desglose oficial de POST /Citas/cotizar.
class SolicitarCitaScreen extends ConsumerStatefulWidget {
  final Actividad actividad;

  const SolicitarCitaScreen({super.key, required this.actividad});

  @override
  ConsumerState<SolicitarCitaScreen> createState() =>
      _SolicitarCitaScreenState();
}

class _SolicitarCitaScreenState extends ConsumerState<SolicitarCitaScreen> {
  DateTime _fechaProgramada = DateTime.now().add(
    const Duration(hours: 1, minutes: 5),
  );
  int? _ultimaCiudadCotizadaId;
  bool _cotizacionInicialDisparada = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      final estado = ref.read(citasProvider);
      if (estado.latitud == null) {
        ref.read(citasProvider.notifier).obtenerUbicacionActual();
      }
    });
  }

  void _dispararCotizacion(int? ciudadId) {
    _ultimaCiudadCotizadaId = ciudadId;
    _cotizacionInicialDisparada = true;
    ref
        .read(citasProvider.notifier)
        .cotizarServicio(
          actividadId: widget.actividad.id,
          fechaProgramada: _fechaProgramada,
          ciudadId: ciudadId,
        );
  }

  bool _esHorarioValido(DateTime fechaSeleccionada) {
    final minimoPermitido = DateTime.now().add(const Duration(hours: 1));
    return !fechaSeleccionada.isBefore(minimoPermitido);
  }

  Future<void> _seleccionarFechaYHora() async {
    final ahora = DateTime.now();
    final fecha = await showDatePicker(
      context: context,
      initialDate: _fechaProgramada,
      firstDate: ahora,
      lastDate: ahora.add(const Duration(days: 30)),
    );
    if (fecha == null || !mounted) return;

    final hora = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_fechaProgramada),
    );
    if (hora == null || !mounted) return;

    final combinada = DateTime(
      fecha.year,
      fecha.month,
      fecha.day,
      hora.hour,
      hora.minute,
    );

    if (!_esHorarioValido(combinada)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'El servicio debe programarse mínimo 1 hora después de la hora actual.',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _fechaProgramada = combinada);
    _dispararCotizacion(ref.read(citasProvider).ciudadSeleccionada?.id);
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
    final citasState = ref.watch(citasProvider);
    const colorPrimario = Colors.deepOrange;
    final mediosPagoAsync = ref.watch(mediosPagoProvider);
    final ciudadesAsync = ref.watch(ciudadesProvider);

    ref.listen<CitasState>(citasProvider, (previous, next) {
      if (next.error != null && next.error != previous?.error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(next.error!), backgroundColor: Colors.red),
        );
      }
    });

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: const CustomBackButton(),
        title: const Text(
          'Solicitar servicio',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 19,
            color: Colors.black,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 0. CIUDAD DE COBERTURA (Autoselección Bogotá D.C. en MVP; dropdown automático si hay >1)
              ciudadesAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: LinearProgressIndicator(minHeight: 2),
                ),
                error: (err, _) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'No se pudo verificar cobertura: $err',
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  ),
                ),
                data: (ciudades) {
                  if (ciudades.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text(
                        'No hay ciudades con cobertura activa en este momento.',
                        style: TextStyle(color: Colors.red, fontSize: 13),
                      ),
                    );
                  }

                  final ciudadActual =
                      citasState.ciudadSeleccionada ?? ciudades.first;

                  if (citasState.ciudadSeleccionada == null) {
                    Future.microtask(() {
                      ref
                          .read(citasProvider.notifier)
                          .seleccionarCiudad(ciudades.first);
                      _dispararCotizacion(ciudades.first.id);
                    });
                  } else if (!_cotizacionInicialDisparada ||
                      _ultimaCiudadCotizadaId != ciudadActual.id) {
                    Future.microtask(
                      () => _dispararCotizacion(ciudadActual.id),
                    );
                  }

                  if (ciudades.length == 1) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.location_city_rounded,
                              size: 18,
                              color: Colors.blue,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Cobertura activa: ${ciudadActual.nombre}, ${ciudadActual.paisNombre}',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.blue[900],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: DropdownButtonFormField<int>(
                      initialValue: ciudadActual.id,
                      decoration: InputDecoration(
                        labelText: 'Ciudad del servicio',
                        prefixIcon: const Icon(Icons.location_city_rounded),
                        filled: true,
                        fillColor: Colors.grey[100],
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      items: ciudades
                          .map(
                            (c) => DropdownMenuItem(
                              value: c.id,
                              child: Text(
                                '${c.nombre} (${c.departamentoNombre})',
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val == null) return;
                        final elegida = ciudades.firstWhere((c) => c.id == val);
                        ref
                            .read(citasProvider.notifier)
                            .seleccionarCiudad(elegida);
                        _dispararCotizacion(elegida.id);
                      },
                    ),
                  );
                },
              ),

              // 1. FILA INTERACTIVA DE DIRECCIÓN
              InkWell(
                onTap: () => context.push('/detalles-direccion'),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.home_outlined,
                          size: 24,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              citasState.tieneDireccion
                                  ? citasState.direccionPrincipal
                                  : 'Agregar dirección del servicio',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: citasState.tieneDireccion
                                    ? Colors.black
                                    : colorPrimario,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              citasState.tieneDireccion
                                  ? '${citasState.tipoEdificio} • ${citasState.otrosDetalles}'
                                  : 'Toca aquí para ingresar calle, apto y GPS',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey[600],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (citasState.latitud != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'GPS verificado (${citasState.etiquetaUbicacion})',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.green[700],
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.black54,
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),

              // 2. FILA INTERACTIVA DE NOTAS
              InkWell(
                onTap: () => context.push('/detalles-direccion'),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.note_alt_outlined,
                        size: 24,
                        color: Colors.black87,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Instrucciones de llegada',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              citasState.notasOperador.isNotEmpty
                                  ? citasState.notasOperador
                                  : 'Agregar notas para el operador',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[600],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.black54,
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),

              // 3. FILA INTERACTIVA DE FECHA Y HORA (+1 HORA MÍNIMO)
              InkWell(
                onTap: _seleccionarFechaYHora,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.access_time_rounded,
                        size: 24,
                        color: Colors.black87,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _formatearFecha(_fechaProgramada),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Mínimo 1 hora después de la hora actual',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.black54,
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 24),

              // 4. MÉTODO DE PAGO (Dinámico desde Base de Datos)
              const Row(
                children: [
                  Icon(Icons.account_balance_wallet_outlined, size: 22),
                  SizedBox(width: 12),
                  Text(
                    'Método de pago',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              mediosPagoAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
                error: (err, _) => Text(
                  'No se pudieron cargar los métodos de pago: $err',
                  style: const TextStyle(color: Colors.red, fontSize: 13),
                ),
                data: (medios) {
                  if (medios.isEmpty) {
                    return Text(
                      'No hay métodos de pago habilitados en este momento.',
                      style: TextStyle(color: Colors.grey[600], fontSize: 14),
                    );
                  }

                  if (citasState.medioPagoSeleccionado == null) {
                    Future.microtask(() {
                      ref
                          .read(citasProvider.notifier)
                          .seleccionarMetodoPago(medios.first);
                    });
                  }

                  return Column(
                    children: medios.map((medio) {
                      final seleccionado =
                          citasState.medioPagoSeleccionado?.id == medio.id;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _buildMetodoPagoTile(
                          titulo: medio.nombre,
                          subtitulo: medio.esPorApi
                              ? 'Pago en línea (${medio.monedaPorDefecto})'
                              : '${medio.tipoIntegracion} (${medio.monedaPorDefecto})',
                          icono: _iconoPorCodigo(medio.codigo),
                          seleccionado: seleccionado,
                          onTap: () => ref
                              .read(citasProvider.notifier)
                              .seleccionarMetodoPago(medio),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const Divider(height: 32),

              // 5. RESUMEN DEL SERVICIO
              Row(
                children: [
                  const Icon(Icons.handyman_outlined, size: 24),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.actividad.nombre,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (widget.actividad.requiereEquipo)
                          Text(
                            'Incluye equipo especializado',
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
              const SizedBox(height: 20),

              // 6. COTIZACIÓN OFICIAL EN TIEMPO REAL DESDE EL BACKEND (.NET 10)
              _buildBloqueCotizacion(citasState),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: citasState.isLoading
              ? const SizedBox(
                  height: 52,
                  child: Center(child: CircularProgressIndicator()),
                )
              : FilledButton(
                  onPressed: citasState.isCotizando
                      ? null
                      : () async {
                          if (!_esHorarioValido(_fechaProgramada)) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Ajusta la hora: debe ser mínimo 1 hora después de ahora.',
                                ),
                                backgroundColor: Colors.red,
                              ),
                            );
                            return;
                          }

                          final exito = await ref
                              .read(citasProvider.notifier)
                              .solicitarCita(
                                actividadId: widget.actividad.id,
                                fechaProgramada: _fechaProgramada,
                              );

                          if (exito && context.mounted) {
                            final estadoActual = ref.read(citasProvider);
                            final confirmada = estadoActual.citaConfirmada;

                            context.go(
                              '/buscando-operador',
                              extra: BuscandoOperadorArgs(
                                citaId: confirmada?.citaId,
                                nombreServicio: widget.actividad.nombre,
                                fechaProgramada: _fechaProgramada,
                                direccion: estadoActual.direccionCompleta,
                                metodoPago:
                                    estadoActual
                                        .medioPagoSeleccionado
                                        ?.nombre ??
                                    'Pago digital',
                                totalPagar:
                                    confirmada?.totalPagar ??
                                    estadoActual
                                        .cotizacionActual
                                        ?.precioTotal ??
                                    widget.actividad.precioBase.toInt(),
                              ),
                            );
                          }
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: colorPrimario,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  child: const Text(
                    'Confirmar y solicitar',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildBloqueCotizacion(CitasState citasState) {
    if (citasState.isCotizando) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            SizedBox(
              height: 18,
              width: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Text('Calculando tarifa oficial en el servidor...'),
          ],
        ),
      );
    }

    if (citasState.errorCotizacion != null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              citasState.errorCotizacion!,
              style: const TextStyle(color: Colors.red, fontSize: 13),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () =>
                  _dispararCotizacion(citasState.ciudadSeleccionada?.id),
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Reintentar cotización'),
            ),
          ],
        ),
      );
    }

    final cotizacion = citasState.cotizacionActual;
    if (cotizacion == null) {
      return _buildFilaPrecio(
        'Tarifa base de referencia',
        CurrencyFormatter.format(widget.actividad.precioBase),
        isTotal: true,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...cotizacion.items.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildFilaPrecio(
              item.concepto,
              CurrencyFormatter.format(item.valor),
            ),
          ),
        ),
        const Divider(height: 24),
        _buildFilaPrecio(
          'Total oficial (${cotizacion.moneda})',
          CurrencyFormatter.format(cotizacion.precioTotal),
          isTotal: true,
        ),
      ],
    );
  }

  Widget _buildMetodoPagoTile({
    required String titulo,
    required String subtitulo,
    required IconData icono,
    required bool seleccionado,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: seleccionado ? Colors.black87 : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            Icon(icono, color: Colors.black87),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    subtitulo,
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
            Icon(
              seleccionado
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off,
              color: seleccionado ? Colors.black : Colors.grey,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilaPrecio(String label, String valor, {bool isTotal = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: isTotal ? 18 : 15,
              fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
              color: isTotal ? Colors.black : Colors.grey[700],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          valor,
          style: TextStyle(
            fontSize: isTotal ? 20 : 15,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
      ],
    );
  }
}

IconData _iconoPorCodigo(String codigo) {
  switch (codigo.toUpperCase()) {
    case 'NEQUI':
      return Icons.phone_android_rounded;
    case 'PSE':
      return Icons.account_balance_rounded;
    case 'MERCADOPAGO':
      return Icons.credit_card_rounded;
    default:
      return Icons.payments_outlined;
  }
}
