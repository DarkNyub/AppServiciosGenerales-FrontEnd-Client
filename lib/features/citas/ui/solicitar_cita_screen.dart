import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../catalogos/data/catalogos_repository.dart';
import '../../catalogos/providers/catalogos_provider.dart';
import '../data/citas_repository.dart';
import '../providers/citas_provider.dart';
import 'buscando_operador_screen.dart';

/// Pantalla de configuración, formulario dinámico (Ley 1581), recurrencia y cotización oficial de una Cita.
///
/// Contexto: App Cliente - Confirmación previa al pago/emparejamiento.
/// Reglas UI/Negocio: Cero hardcode; lee límites operativos de ParametrosSistema, logos de pago desde ImagenUrl y avisos superiores.
class SolicitarCitaScreen extends ConsumerStatefulWidget {
  final Actividad actividad;

  const SolicitarCitaScreen({super.key, required this.actividad});

  @override
  ConsumerState<SolicitarCitaScreen> createState() =>
      _SolicitarCitaScreenState();
}

class _SolicitarCitaScreenState extends ConsumerState<SolicitarCitaScreen> {
  DateTime? _fechaProgramada;
  bool _fechaInicializadaDesdeBd = false;
  int? _ultimaCiudadCotizadaId;
  bool _cotizacionInicialDisparada = false;

  // --- ESTADO DE FORMULARIO DINÁMICO Y LEY 1581 ---
  final Map<int, TextEditingController> _textoControllers = {};
  final Map<int, String> _valoresCampos = {};
  bool _aceptaLey1581 = false;

  // --- ESTADO DE RECURRENCIA (GOBERNADO POR PARÁMETROS DE BD) ---
  bool _esRecurrente = false;
  final List<DateTime> _fechasAdicionales = [];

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

  @override
  void dispose() {
    for (final ctrl in _textoControllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerParaCampo(int campoId) {
    return _textoControllers.putIfAbsent(campoId, () {
      final ctrl = TextEditingController(text: _valoresCampos[campoId] ?? '');
      ctrl.addListener(() {
        _valoresCampos[campoId] = ctrl.text;
      });
      return ctrl;
    });
  }

  void _dispararCotizacion(int? ciudadId, DateTime fecha) {
    _ultimaCiudadCotizadaId = ciudadId;
    _cotizacionInicialDisparada = true;
    ref
        .read(citasProvider.notifier)
        .cotizarServicio(
          actividadId: widget.actividad.id,
          fechaProgramada: fecha,
          ciudadId: ciudadId,
        );
  }

  bool _esHorarioValido(
    DateTime fechaSeleccionada,
    ParametrosPublicos parametros,
  ) {
    final ahora = DateTime.now();
    final minimoPermitido = ahora.add(
      Duration(hours: parametros.horasAnticipacionMinima),
    );
    final maximoPermitido = ahora.add(
      Duration(days: parametros.maximoDiasProgramacion),
    );
    return !fechaSeleccionada.isBefore(minimoPermitido) &&
        !fechaSeleccionada.isAfter(maximoPermitido);
  }

  Future<void> _seleccionarFechaYHora(ParametrosPublicos parametros) async {
    final ahora = DateTime.now();
    final fechaBase =
        _fechaProgramada ??
        ahora.add(
          Duration(hours: parametros.horasAnticipacionMinima, minutes: 5),
        );

    final fecha = await showDatePicker(
      context: context,
      initialDate: fechaBase,
      firstDate: ahora,
      lastDate: ahora.add(Duration(days: parametros.maximoDiasProgramacion)),
    );
    if (fecha == null || !mounted) return;

    final hora = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(fechaBase),
    );
    if (hora == null || !mounted) return;

    final combinada = DateTime(
      fecha.year,
      fecha.month,
      fecha.day,
      hora.hour,
      hora.minute,
    );

    if (!_esHorarioValido(combinada, parametros)) {
      AppFeedback.error(
        context,
        'El servicio debe programarse mínimo ${parametros.horasAnticipacionMinima} hora(s) después de ahora y hasta ${parametros.maximoDiasProgramacion} días.',
      );
      return;
    }

    setState(() {
      _fechaProgramada = combinada;
      final limiteRecurrencia = combinada.add(
        Duration(days: parametros.maximoDiasRecurrencia),
      );
      final limiteGlobal = ahora.add(
        Duration(days: parametros.maximoDiasProgramacion),
      );
      final limiteEfectivo = limiteRecurrencia.isBefore(limiteGlobal)
          ? limiteRecurrencia
          : limiteGlobal;

      final actualizadas = <DateTime>[];
      for (final f in _fechasAdicionales) {
        final ajustada = DateTime(
          f.year,
          f.month,
          f.day,
          combinada.hour,
          combinada.minute,
        );
        if (ajustada.isAfter(combinada) && !ajustada.isAfter(limiteEfectivo)) {
          actualizadas.add(ajustada);
        }
      }
      _fechasAdicionales
        ..clear()
        ..addAll(actualizadas..sort());
    });

    _dispararCotizacion(
      ref.read(citasProvider).ciudadSeleccionada?.id,
      combinada,
    );
  }

  Future<void> _agregarFechaRecurrente(ParametrosPublicos parametros) async {
    final fechaBase = _fechaProgramada;
    if (fechaBase == null) return;

    final inicioDia = DateTime(fechaBase.year, fechaBase.month, fechaBase.day);
    final primerDiaExtra = inicioDia.add(const Duration(days: 1));
    final limitePorRecurrencia = inicioDia.add(
      Duration(days: parametros.maximoDiasRecurrencia),
    );
    final limitePorProgramacion = DateTime.now().add(
      Duration(days: parametros.maximoDiasProgramacion),
    );
    final ultimoDiaPermitido =
        limitePorRecurrencia.isBefore(limitePorProgramacion)
        ? limitePorRecurrencia
        : DateTime(
            limitePorProgramacion.year,
            limitePorProgramacion.month,
            limitePorProgramacion.day,
          );

    if (ultimoDiaPermitido.isBefore(primerDiaExtra)) {
      AppFeedback.info(
        context,
        'La fecha base está demasiado cerca del horizonte máximo de programación.',
      );
      return;
    }

    final fecha = await showDatePicker(
      context: context,
      initialDate: primerDiaExtra,
      firstDate: primerDiaExtra,
      lastDate: ultimoDiaPermitido,
    );
    if (fecha == null || !mounted) return;

    final sesion = DateTime(
      fecha.year,
      fecha.month,
      fecha.day,
      fechaBase.hour,
      fechaBase.minute,
    );

    if (_fechasAdicionales.any((f) => f.isAtSameMomentAs(sesion))) {
      AppFeedback.info(
        context,
        'Esa fecha ya está agregada en tu serie recurrente.',
      );
      return;
    }

    setState(() {
      _fechasAdicionales.add(sesion);
      _fechasAdicionales.sort();
    });
  }

  Future<void> _seleccionarFechaCampo(CampoActividad campo) async {
    final ahora = DateTime.now();
    final elegida = await showDatePicker(
      context: context,
      initialDate: ahora,
      firstDate: DateTime(1920),
      lastDate: ahora.add(const Duration(days: 365 * 2)),
    );
    if (elegida == null || !mounted) return;

    final iso =
        '${elegida.year.toString().padLeft(4, '0')}-${elegida.month.toString().padLeft(2, '0')}-${elegida.day.toString().padLeft(2, '0')}';
    setState(() {
      _valoresCampos[campo.id] = iso;
    });
  }

  String _formatearFecha(DateTime dt) {
    final dia = dt.day.toString().padLeft(2, '0');
    final mes = dt.month.toString().padLeft(2, '0');
    final hora = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$dia/$mes/${dt.year} • $hora:$min';
  }

  String _formatearSoloFecha(DateTime dt) {
    final dia = dt.day.toString().padLeft(2, '0');
    final mes = dt.month.toString().padLeft(2, '0');
    return '$dia/$mes/${dt.year}';
  }

  List<RespuestaCampoInput>? _validarYConstruirRespuestas(
    List<CampoActividad> campos,
  ) {
    final respuestas = <RespuestaCampoInput>[];
    final tieneSensibles = campos.any((c) => c.esDatoSensible);

    for (final campo in campos) {
      var valor = (_valoresCampos[campo.id] ?? '').trim();
      if (campo.tipoDato == 'BOOLEANO' && valor.isEmpty) {
        valor = 'false';
      }

      if (campo.requerido && valor.isEmpty) {
        AppFeedback.error(
          context,
          'Completa el campo obligatorio: ${campo.etiqueta}',
        );
        return null;
      }

      if (valor.isNotEmpty) {
        respuestas.add(
          RespuestaCampoInput(campoActividadId: campo.id, valor: valor),
        );
      }
    }

    if (tieneSensibles && !_aceptaLey1581) {
      AppFeedback.error(
        context,
        'Debes aceptar la autorización de tratamiento de datos sensibles (Ley 1581).',
      );
      return null;
    }

    return respuestas;
  }

  @override
  Widget build(BuildContext context) {
    final citasState = ref.watch(citasProvider);
    const colorPrimario = Colors.deepOrange;
    final mediosPagoAsync = ref.watch(mediosPagoProvider);
    final ciudadesAsync = ref.watch(ciudadesProvider);
    final parametrosAsync = ref.watch(parametrosPublicosProvider);
    final camposAsync = ref.watch(
      camposSolicitudActividadProvider(widget.actividad.id),
    );

    final parametros = parametrosAsync.asData?.value;
    if (parametros != null && !_fechaInicializadaDesdeBd) {
      _fechaInicializadaDesdeBd = true;
      Future.microtask(() {
        if (!mounted) return;
        setState(() {
          _fechaProgramada = DateTime.now().add(
            Duration(hours: parametros.horasAnticipacionMinima, minutes: 5),
          );
        });
      });
    }

    ref.listen<CitasState>(citasProvider, (previous, next) {
      if (ModalRoute.of(context)?.isCurrent != true) return;
      if (next.error != null && next.error != previous?.error) {
        AppFeedback.error(context, next.error!);
      }
    });

    final totalSesiones = 1 + (_esRecurrente ? _fechasAdicionales.length : 0);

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
              // 0. CIUDAD DE COBERTURA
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
                      if (_fechaProgramada != null) {
                        _dispararCotizacion(
                          ciudades.first.id,
                          _fechaProgramada!,
                        );
                      }
                    });
                  } else if (_fechaProgramada != null &&
                      (!_cotizacionInicialDisparada ||
                          _ultimaCiudadCotizadaId != ciudadActual.id)) {
                    Future.microtask(
                      () => _dispararCotizacion(
                        ciudadActual.id,
                        _fechaProgramada!,
                      ),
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
                        if (_fechaProgramada != null) {
                          _dispararCotizacion(elegida.id, _fechaProgramada!);
                        }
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
                                  ? [
                                      if (citasState.zonaLocalidad.isNotEmpty)
                                        citasState.zonaLocalidad,
                                      if (citasState.tipoEdificio.isNotEmpty)
                                        citasState.tipoEdificio,
                                      if (citasState.otrosDetalles.isNotEmpty)
                                        citasState.otrosDetalles,
                                    ].join(' • ')
                                  : 'Toca aquí para elegir en el mapa, calle y apto',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey[600],
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (citasState.latitud != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                citasState.etiquetaUbicacion.isNotEmpty
                                    ? 'Ubicación confirmada en mapa (${citasState.etiquetaUbicacion})'
                                    : 'Ubicación confirmada en mapa',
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
                                  : 'Agregar notas para el prestador',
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

              // 3. FECHA, HORA Y RECURRENCIA (100 % PARAMETRIZADO DESDE BD)
              parametrosAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: LinearProgressIndicator(minHeight: 2),
                ),
                error: (err, _) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'No se pudieron cargar reglas de agendamiento: $err',
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          AppFeedback.cerrarActual();
                          ref.invalidate(parametrosPublicosProvider);
                        },
                        child: const Text('Reintentar'),
                      ),
                    ],
                  ),
                ),
                data: (params) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: () => _seleccionarFechaYHora(params),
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
                                    _fechaProgramada != null
                                        ? _formatearFecha(_fechaProgramada!)
                                        : 'Calculando horario disponible...',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    'Mínimo ${params.horasAnticipacionMinima} hora(s) de anticipación',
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
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Programar servicio recurrente',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        'Hasta ${params.maximoDiasRecurrencia} días • cada sesión se paga y gestiona de forma independiente',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                      value: _esRecurrente,
                      onChanged: (val) {
                        setState(() {
                          _esRecurrente = val;
                          if (!val) _fechasAdicionales.clear();
                        });
                      },
                    ),
                    if (_esRecurrente && _fechaProgramada != null) ...[
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Chip(
                            avatar: const Icon(Icons.event_available, size: 16),
                            label: Text(
                              'Base: ${_formatearSoloFecha(_fechaProgramada!)}',
                            ),
                          ),
                          ..._fechasAdicionales.map(
                            (f) => InputChip(
                              label: Text(_formatearSoloFecha(f)),
                              onDeleted: () {
                                setState(() => _fechasAdicionales.remove(f));
                              },
                            ),
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.add, size: 18),
                            label: const Text('Agregar día'),
                            onPressed: () => _agregarFechaRecurrente(params),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ),
              ),

              // 3C. FORMULARIO DINÁMICO DE LA ACTIVIDAD (OCP + LEY 1581)
              camposAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: LinearProgressIndicator(minHeight: 2),
                ),
                error: (err, _) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    'No se pudieron cargar los requisitos de la actividad: $err',
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  ),
                ),
                data: (campos) {
                  if (campos.isEmpty) return const SizedBox.shrink();
                  final tieneSensibles = campos.any((c) => c.esDatoSensible);

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Divider(height: 28),
                      const Row(
                        children: [
                          Icon(Icons.assignment_outlined, size: 22),
                          SizedBox(width: 10),
                          Text(
                            'Detalles requeridos del servicio',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ...campos.map(_buildCampoDinamico),
                      if (tieneSensibles) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.amber.shade300),
                          ),
                          child: CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            value: _aceptaLey1581,
                            onChanged: (v) =>
                                setState(() => _aceptaLey1581 = v ?? false),
                            title: const Text(
                              'Autorización de datos sensibles (Ley 1581)',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: const Text(
                              'Autorizo el tratamiento confidencial de los datos clínicos o sensibles ingresados únicamente para prestar este servicio.',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
              const Divider(height: 24),

              // 4. MÉTODO DE PAGO (Dinámico desde BD con ImagenUrl)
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

                  final pasarelasEnLinea = medios
                      .where((m) => m.esPorApi)
                      .toList();
                  final opcionesVisibles = pasarelasEnLinea.isNotEmpty
                      ? pasarelasEnLinea
                      : medios;

                  final seleccionValida = opcionesVisibles.any(
                    (m) => m.id == citasState.medioPagoSeleccionado?.id,
                  );

                  if (!seleccionValida) {
                    Future.microtask(() {
                      if (!mounted) return;
                      ref
                          .read(citasProvider.notifier)
                          .seleccionarMetodoPago(opcionesVisibles.first);
                    });
                  }

                  return Column(
                    children: opcionesVisibles.map((medio) {
                      final seleccionado =
                          citasState.medioPagoSeleccionado?.id == medio.id;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _buildMetodoPagoTile(
                          titulo: medio.nombre,
                          subtitulo: medio.esPorApi
                              ? 'Pago seguro en línea (${medio.monedaPorDefecto})'
                              : '${medio.tipoIntegracion} (${medio.monedaPorDefecto})',
                          imagenUrl: medio.imagenUrl,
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
                        if (totalSesiones > 1)
                          Text(
                            '$totalSesiones sesiones programadas (pago independiente por sesión)',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.blue[800],
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // 6. COTIZACIÓN OFICIAL EN TIEMPO REAL DESDE EL BACKEND
              _buildBloqueCotizacion(citasState, totalSesiones),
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
                  onPressed:
                      citasState.isCotizando ||
                          parametros == null ||
                          _fechaProgramada == null
                      ? null
                      : () async {
                          final fechaElegida = _fechaProgramada!;
                          if (!_esHorarioValido(fechaElegida, parametros)) {
                            AppFeedback.error(
                              context,
                              'Ajusta la hora: debe tener mínimo ${parametros.horasAnticipacionMinima} hora(s) de anticipación.',
                            );
                            return;
                          }

                          final campos = camposAsync.asData?.value ?? const [];
                          final respuestas = _validarYConstruirRespuestas(
                            campos,
                          );
                          if (respuestas == null) return;

                          final exito = await ref
                              .read(citasProvider.notifier)
                              .solicitarCita(
                                actividadId: widget.actividad.id,
                                fechaProgramada: fechaElegida,
                                respuestasCampos: respuestas,
                                aceptaTratamientoDatosSensibles: _aceptaLey1581,
                                fechasAdicionales: _esRecurrente
                                    ? _fechasAdicionales
                                    : null,
                              );

                          if (exito && context.mounted) {
                            final estadoActual = ref.read(citasProvider);
                            final confirmada = estadoActual.citaConfirmada;

                            context.go(
                              '/buscando-operador',
                              extra: BuscandoOperadorArgs(
                                citaId: confirmada?.citaId,
                                nombreServicio: totalSesiones > 1
                                    ? '${widget.actividad.nombre} ($totalSesiones sesiones)'
                                    : widget.actividad.nombre,
                                fechaProgramada: fechaElegida,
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
                  child: Text(
                    totalSesiones > 1
                        ? 'Confirmar $totalSesiones sesiones'
                        : 'Confirmar y solicitar',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildCampoDinamico(CampoActividad campo) {
    final titulo = campo.requerido ? '${campo.etiqueta} *' : campo.etiqueta;
    final decoracion = InputDecoration(
      labelText: titulo,
      helperText: campo.esDatoSensible
          ? 'Dato protegido bajo Ley 1581 / Habeas Data'
          : null,
      filled: true,
      fillColor: Colors.grey[100],
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    );

    Widget control;
    switch (campo.tipoDato) {
      case 'BOOLEANO':
        final activo = (_valoresCampos[campo.id] ?? 'false') == 'true';
        control = SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          tileColor: Colors.grey[100],
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          title: Text(titulo, style: const TextStyle(fontSize: 14)),
          subtitle: campo.esDatoSensible
              ? const Text(
                  'Dato protegido Ley 1581',
                  style: TextStyle(fontSize: 11),
                )
              : null,
          value: activo,
          onChanged: (v) {
            setState(() => _valoresCampos[campo.id] = v ? 'true' : 'false');
          },
        );
        break;

      case 'SELECCION':
        final opciones = campo.opciones;
        final actual = _valoresCampos[campo.id];
        control = DropdownButtonFormField<String>(
          initialValue: opciones.contains(actual) ? actual : null,
          decoration: decoracion,
          items: opciones
              .map((op) => DropdownMenuItem(value: op, child: Text(op)))
              .toList(),
          onChanged: (v) {
            setState(() => _valoresCampos[campo.id] = v ?? '');
          },
        );
        break;

      case 'FECHA':
        final valorFecha = _valoresCampos[campo.id] ?? '';
        control = InkWell(
          onTap: () => _seleccionarFechaCampo(campo),
          borderRadius: BorderRadius.circular(14),
          child: InputDecorator(
            decoration: decoracion,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  valorFecha.isEmpty ? 'Seleccionar fecha' : valorFecha,
                  style: TextStyle(
                    color: valorFecha.isEmpty ? Colors.grey[600] : Colors.black,
                  ),
                ),
                const Icon(Icons.calendar_today_outlined, size: 18),
              ],
            ),
          ),
        );
        break;

      case 'NUMERO':
        control = TextField(
          controller: _controllerParaCampo(campo.id),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: decoracion,
        );
        break;

      default:
        control = TextField(
          controller: _controllerParaCampo(campo.id),
          maxLines: 2,
          minLines: 1,
          decoration: decoracion,
        );
    }

    return Padding(padding: const EdgeInsets.only(bottom: 12), child: control);
  }

  Widget _buildBloqueCotizacion(CitasState citasState, int totalSesiones) {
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
              onPressed: _fechaProgramada == null
                  ? null
                  : () {
                      AppFeedback.cerrarActual();
                      _dispararCotizacion(
                        citasState.ciudadSeleccionada?.id,
                        _fechaProgramada!,
                      );
                    },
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
          totalSesiones > 1
              ? 'Valor por sesión (${cotizacion.moneda})'
              : 'Total oficial (${cotizacion.moneda})',
          CurrencyFormatter.format(cotizacion.precioTotal),
          isTotal: true,
        ),
        if (totalSesiones > 1) ...[
          const SizedBox(height: 6),
          Text(
            'Cada una de las $totalSesiones sesiones se cobra de forma independiente.',
            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
          ),
        ],
      ],
    );
  }

  Widget _buildIconoMetodoPago(String? imagenUrl) {
    const fallback = Icon(Icons.payments_outlined, color: Colors.black87);
    if (imagenUrl == null || imagenUrl.trim().isEmpty) {
      return fallback;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.network(
        imagenUrl.trim(),
        width: 28,
        height: 28,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }

  Widget _buildMetodoPagoTile({
    required String titulo,
    required String subtitulo,
    required String? imagenUrl,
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
            _buildIconoMetodoPago(imagenUrl),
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
