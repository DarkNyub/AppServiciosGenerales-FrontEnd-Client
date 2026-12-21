import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../catalogos/providers/catalogos_provider.dart';
import '../data/geocoding_service.dart';
import '../providers/citas_provider.dart';

/// Pantalla de selección de ubicación en mapa interactivo, búsqueda de dirección/localidad y detalles de llegada.
///
/// Contexto: App Cliente - Configuración del punto exacto del servicio con geocodificación humana (OSM/Nominatim).
/// Reglas UI/Negocio: Cero coordenadas crudas visibles, cero hardcode de localidades y opciones leídas de ParametrosSistema.
class DetallesDireccionScreen extends ConsumerStatefulWidget {
  const DetallesDireccionScreen({super.key});

  @override
  ConsumerState<DetallesDireccionScreen> createState() =>
      _DetallesDireccionScreenState();
}

class _DetallesDireccionScreenState
    extends ConsumerState<DetallesDireccionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _mapController = MapController();

  late final TextEditingController _buscadorCtrl;
  late final TextEditingController _direccionCtrl;
  late final TextEditingController _zonaCtrl;
  late final TextEditingController _detallesCtrl;
  late final TextEditingController _notasCtrl;

  String? _tipoEdificio;
  String? _etiqueta;

  Timer? _debounceMapa;
  Timer? _debounceBusqueda;
  bool _buscandoDirecciones = false;
  bool _ignorandoMovimientoProgramatico = false;
  List<DireccionSugerida> _sugerencias = const [];
  DireccionSugerida? _ultimaSugerenciaMapa;

  @override
  void initState() {
    super.initState();
    final estadoActual = ref.read(citasProvider);
    _buscadorCtrl = TextEditingController();
    _direccionCtrl = TextEditingController(
      text: estadoActual.direccionPrincipal,
    );
    _zonaCtrl = TextEditingController(text: estadoActual.zonaLocalidad);
    _detallesCtrl = TextEditingController(text: estadoActual.otrosDetalles);
    _notasCtrl = TextEditingController(text: estadoActual.notasOperador);
    _tipoEdificio = estadoActual.tipoEdificio;
    _etiqueta = estadoActual.etiquetaUbicacion;

    Future.microtask(() async {
      final estado = ref.read(citasProvider);
      if (estado.latitud != null &&
          estado.longitud != null &&
          estado.direccionSugeridaMapa.isEmpty) {
        final sugerida = await ref
            .read(citasProvider.notifier)
            .seleccionarPuntoEnMapa(
              latitud: estado.latitud!,
              longitud: estado.longitud!,
            );
        if (mounted && sugerida != null) {
          _actualizarCamposDesdeSugerencia(sugerida, soloSiVacio: true);
        }
      }
    });
  }

  @override
  void dispose() {
    _debounceMapa?.cancel();
    _debounceBusqueda?.cancel();
    _buscadorCtrl.dispose();
    _direccionCtrl.dispose();
    _zonaCtrl.dispose();
    _detallesCtrl.dispose();
    _notasCtrl.dispose();
    super.dispose();
  }

  LatLng _centroInicial(CitasState citasState) {
    if (citasState.latitud != null && citasState.longitud != null) {
      return LatLng(citasState.latitud!, citasState.longitud!);
    }
    final ciudad = citasState.ciudadSeleccionada;
    if (ciudad != null && (ciudad.latitud != 0 || ciudad.longitud != 0)) {
      return LatLng(ciudad.latitud, ciudad.longitud);
    }
    return const LatLng(4.7110, -74.0721);
  }

  void _moverMapaProgramaticamente(LatLng destino, {double zoom = 16.5}) {
    _ignorandoMovimientoProgramatico = true;
    _mapController.move(destino, zoom);
    Future.delayed(const Duration(milliseconds: 350), () {
      _ignorandoMovimientoProgramatico = false;
    });
  }

  void _actualizarCamposDesdeSugerencia(
    DireccionSugerida sugerida, {
    required bool soloSiVacio,
  }) {
    setState(() => _ultimaSugerenciaMapa = sugerida);
    if (!soloSiVacio || _direccionCtrl.text.trim().isEmpty) {
      _direccionCtrl.text = sugerida.direccionPrincipal;
    }
    if (sugerida.zonaLocalidad.isNotEmpty &&
        (!soloSiVacio || _zonaCtrl.text.trim().isEmpty)) {
      _zonaCtrl.text = sugerida.zonaLocalidad;
    }
  }

  void _programarResolucionPunto(LatLng punto) {
    _debounceMapa?.cancel();
    _debounceMapa = Timer(const Duration(milliseconds: 650), () async {
      if (!mounted) return;
      final sugerida = await ref
          .read(citasProvider.notifier)
          .seleccionarPuntoEnMapa(
            latitud: punto.latitude,
            longitud: punto.longitude,
          );
      if (!mounted || sugerida == null) return;
      _actualizarCamposDesdeSugerencia(sugerida, soloSiVacio: true);
    });
  }

  void _alEscribirBusqueda(String texto) {
    _debounceBusqueda?.cancel();
    final limpio = texto.trim();
    if (limpio.length < 3) {
      setState(() {
        _sugerencias = const [];
        _buscandoDirecciones = false;
      });
      return;
    }

    _debounceBusqueda = Timer(const Duration(milliseconds: 500), () async {
      if (!mounted) return;
      setState(() => _buscandoDirecciones = true);

      try {
        final ciudad = ref.read(citasProvider).ciudadSeleccionada;
        final resultados = await ref
            .read(geocodingServiceProvider)
            .buscarDirecciones(
              texto: limpio,
              ciudadNombre: ciudad?.nombre ?? 'Bogotá D.C.',
              paisNombre: ciudad?.paisNombre ?? 'Colombia',
            );
        if (!mounted) return;
        setState(() {
          _sugerencias = resultados;
          _buscandoDirecciones = false;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() => _buscandoDirecciones = false);
      }
    });
  }

  void _elegirSugerenciaBuscador(DireccionSugerida sugerida) {
    FocusScope.of(context).unfocus();
    ref.read(citasProvider.notifier).aplicarDireccionSugerida(sugerida);
    _moverMapaProgramaticamente(
      LatLng(sugerida.latitud, sugerida.longitud),
      zoom: 16.8,
    );
    _actualizarCamposDesdeSugerencia(sugerida, soloSiVacio: false);
    setState(() {
      _sugerencias = const [];
      _buscadorCtrl.clear();
    });
    AppFeedback.exito(
      context,
      'Ubicación ajustada: ${sugerida.descripcionCompleta}',
    );
  }

  Future<void> _centrarEnMiGps() async {
    final sugerida = await ref
        .read(citasProvider.notifier)
        .obtenerUbicacionActual(moverPinServicio: true);
    if (!mounted) return;

    final estado = ref.read(citasProvider);
    if (estado.latitud != null && estado.longitud != null) {
      _moverMapaProgramaticamente(
        LatLng(estado.latitud!, estado.longitud!),
        zoom: 16.8,
      );
    }

    if (sugerida != null) {
      _actualizarCamposDesdeSugerencia(sugerida, soloSiVacio: false);
      AppFeedback.exito(
        context,
        'Ubicación detectada: ${sugerida.descripcionCompleta}',
      );
    }
  }

  InputDecoration _fieldDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: Colors.grey[500], fontSize: 15),
      filled: true,
      fillColor: Colors.grey[100],
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final citasState = ref.watch(citasProvider);
    final parametrosAsync = ref.watch(parametrosPublicosProvider);
    const colorPrimario = Colors.deepOrange;

    ref.listen<CitasState>(citasProvider, (previous, next) {
      if (next.error != null && next.error != previous?.error) {
        AppFeedback.error(context, next.error!);
      }
    });

    final parametros = parametrosAsync.asData?.value;
    final tiposEdificio = parametros?.tiposEdificio ?? const <String>[];
    final etiquetas = parametros?.etiquetasUbicacion ?? const <String>[];

    final tipoActual = tiposEdificio.contains(_tipoEdificio)
        ? _tipoEdificio
        : (tiposEdificio.isNotEmpty ? tiposEdificio.first : null);
    final etiquetaActual = etiquetas.contains(_etiqueta)
        ? _etiqueta
        : (etiquetas.isNotEmpty ? etiquetas.first : null);

    final textoUbicacionHumana = citasState.isFetchingLocation
        ? 'Detectando tu ubicación actual...'
        : citasState.isResolvingAddress
        ? 'Buscando la dirección más cercana...'
        : citasState.direccionSugeridaMapa.isNotEmpty
        ? citasState.direccionSugeridaMapa
        : 'Mueve el mapa o busca tu calle, barrio o localidad';

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: const CustomBackButton(),
        title: const Text(
          'Detalles de la dirección',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: Colors.black,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. BUSCADOR DE DIRECCIÓN, BARRIO O LOCALIDAD
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: Column(
                    children: [
                      TextField(
                        controller: _buscadorCtrl,
                        onChanged: _alEscribirBusqueda,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Buscar calle, barrio o localidad...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _buscandoDirecciones
                              ? const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                )
                              : _buscadorCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close, size: 18),
                                  onPressed: () {
                                    _buscadorCtrl.clear();
                                    setState(() => _sugerencias = const []);
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: Colors.grey[100],
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      if (_sugerencias.isNotEmpty)
                        Container(
                          margin: const EdgeInsets.only(top: 6),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.grey.shade200),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _sugerencias.length,
                            separatorBuilder: (_, _) =>
                                Divider(height: 1, color: Colors.grey.shade200),
                            itemBuilder: (context, index) {
                              final item = _sugerencias[index];
                              return ListTile(
                                dense: true,
                                leading: Icon(
                                  Icons.location_on_outlined,
                                  color: index == 0
                                      ? colorPrimario
                                      : Colors.grey[700],
                                ),
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.direccionPrincipal,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ),
                                    if (index == 0)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colorPrimario.withValues(
                                            alpha: 0.12,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: const Text(
                                          'Más cercana',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.bold,
                                            color: colorPrimario,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                subtitle: item.zonaLocalidad.isNotEmpty
                                    ? Text(
                                        item.zonaLocalidad,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      )
                                    : null,
                                onTap: () => _elegirSugerenciaBuscador(item),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),

                // 2. MAPA INTERACTIVO CON PIN CENTRAL Y BOTÓN MI UBICACIÓN
                SizedBox(
                  height: 240,
                  child: Stack(
                    children: [
                      FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: _centroInicial(citasState),
                          initialZoom: 16.0,
                          onTap: (_, punto) {
                            _moverMapaProgramaticamente(punto, zoom: 16.5);
                            _programarResolucionPunto(punto);
                          },
                          onMapEvent: (event) {
                            if (_ignorandoMovimientoProgramatico) return;
                            if (event is MapEventMoveEnd) {
                              _programarResolucionPunto(event.camera.center);
                            }
                          },
                        ),
                        children: [
                          TileLayer(
                            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName:
                                'com.serviciosgenerales.appCliente',
                          ),
                        ],
                      ),
                      const IgnorePointer(
                        child: Center(
                          child: Padding(
                            padding: EdgeInsets.only(bottom: 34),
                            child: Icon(
                              Icons.location_pin,
                              size: 46,
                              color: colorPrimario,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 12,
                        bottom: 12,
                        child: FloatingActionButton.small(
                          heroTag: 'btn_mi_ubicacion',
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.black87,
                          onPressed: citasState.isFetchingLocation
                              ? null
                              : _centrarEnMiGps,
                          child: citasState.isFetchingLocation
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.my_location_rounded),
                        ),
                      ),
                      Positioned(
                        left: 12,
                        top: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.1),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.touch_app_rounded,
                                size: 15,
                                color: colorPrimario,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Arrastra o toca para ubicar el pin',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 3. TARJETA LEGIBLE DE DIRECCIÓN SUGERIDA (CERO COORDENADAS CRUDAS)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.06),
                    border: Border(
                      bottom: BorderSide(color: Colors.grey.shade200),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        citasState.isResolvingAddress ||
                                citasState.isFetchingLocation
                            ? Icons.sync_rounded
                            : Icons.place_rounded,
                        color: colorPrimario,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Ubicación seleccionada en el mapa',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Colors.grey[700],
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              textoUbicacionHumana,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_ultimaSugerenciaMapa != null)
                        TextButton(
                          onPressed: () {
                            _actualizarCamposDesdeSugerencia(
                              _ultimaSugerenciaMapa!,
                              soloSiVacio: false,
                            );
                            AppFeedback.exito(
                              context,
                              'Dirección sugerida copiada al formulario.',
                            );
                          },
                          child: const Text(
                            'Usar',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                    ],
                  ),
                ),

                // 4. FORMULARIO ESTRUCTURADO DE DETALLES
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Dirección principal (obligatorio)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _direccionCtrl,
                        decoration: _fieldDecoration('Ej: Cl. 100 # 9 - 10'),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Ingresa la dirección principal'
                            : null,
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Barrio / Localidad',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _zonaCtrl,
                        decoration: _fieldDecoration(
                          'Se detecta automáticamente del mapa (Ej: Mazurén, Suba)',
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Tipo de edificio (obligatorio)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      parametrosAsync.when(
                        loading: () =>
                            const LinearProgressIndicator(minHeight: 2),
                        error: (err, _) => Row(
                          children: [
                            Expanded(
                              child: Text(
                                'No se pudieron cargar opciones: $err',
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  ref.invalidate(parametrosPublicosProvider),
                              child: const Text('Reintentar'),
                            ),
                          ],
                        ),
                        data: (_) => DropdownButtonFormField<String>(
                          key: ValueKey(tipoActual),
                          initialValue: tipoActual,
                          decoration: _fieldDecoration(''),
                          items: tiposEdificio
                              .map(
                                (tipo) => DropdownMenuItem(
                                  value: tipo,
                                  child: Text(tipo),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _tipoEdificio = val);
                            }
                          },
                          validator: (v) => v == null || v.isEmpty
                              ? 'Selecciona el tipo de edificio'
                              : null,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Otros detalles (obligatorio)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _detallesCtrl,
                        decoration: _fieldDecoration(
                          'Ej: Torre 8, Apto 502, Casa esquinera',
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Ingresa detalles para ubicarte'
                            : null,
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Notas para el operador (opcional)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _notasCtrl,
                        maxLines: 2,
                        decoration: _fieldDecoration(
                          'Ej: Avisar en portería, timbre dañado...',
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'Marcar como ubicación frecuente',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (etiquetas.isNotEmpty)
                        Wrap(
                          spacing: 12,
                          children: etiquetas.map((opcion) {
                            final seleccionado = etiquetaActual == opcion;
                            return ChoiceChip(
                              label: Text(opcion),
                              selected: seleccionado,
                              onSelected: (_) =>
                                  setState(() => _etiqueta = opcion),
                              selectedColor: colorPrimario.withValues(
                                alpha: 0.12,
                              ),
                              backgroundColor: Colors.grey[100],
                              side: BorderSide(
                                color: seleccionado
                                    ? colorPrimario
                                    : Colors.transparent,
                              ),
                              labelStyle: TextStyle(
                                color: seleccionado
                                    ? colorPrimario
                                    : Colors.black87,
                                fontWeight: seleccionado
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                            );
                          }).toList(),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: FilledButton(
            onPressed: parametros == null
                ? null
                : () {
                    if (citasState.latitud == null ||
                        citasState.longitud == null) {
                      AppFeedback.error(
                        context,
                        'Ubica primero tu punto en el mapa o usa el buscador de dirección.',
                      );
                      return;
                    }
                    if (_formKey.currentState!.validate()) {
                      ref
                          .read(citasProvider.notifier)
                          .guardarDireccion(
                            direccionPrincipal: _direccionCtrl.text.trim(),
                            zonaLocalidad: _zonaCtrl.text.trim(),
                            tipoEdificio: tipoActual ?? '',
                            otrosDetalles: _detallesCtrl.text.trim(),
                            etiquetaUbicacion: etiquetaActual ?? '',
                            notasOperador: _notasCtrl.text.trim(),
                          );
                      context.pop();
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
              'Guardar dirección',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ),
    );
  }
}
