import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/custom_back_button.dart';
import '../../catalogos/providers/catalogos_provider.dart';
import '../providers/citas_provider.dart';

/// Pantalla de captura de dirección estructurada y coordenadas GPS para una Cita.
///
/// Contexto: App Cliente - Configuración del punto de prestación del servicio.
/// Reglas UI/Negocio: Obtiene TIPOS_EDIFICIO y ETIQUETAS_UBICACION desde ParametrosSistema (Cero Hardcode).
class DetallesDireccionScreen extends ConsumerStatefulWidget {
  const DetallesDireccionScreen({super.key});

  @override
  ConsumerState<DetallesDireccionScreen> createState() =>
      _DetallesDireccionScreenState();
}

class _DetallesDireccionScreenState
    extends ConsumerState<DetallesDireccionScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _direccionCtrl;
  late final TextEditingController _detallesCtrl;
  late final TextEditingController _notasCtrl;

  String? _tipoEdificio;
  String? _etiqueta;

  @override
  void initState() {
    super.initState();
    final estadoActual = ref.read(citasProvider);
    _direccionCtrl = TextEditingController(
      text: estadoActual.direccionPrincipal,
    );
    _detallesCtrl = TextEditingController(text: estadoActual.otrosDetalles);
    _notasCtrl = TextEditingController(text: estadoActual.notasOperador);
    _tipoEdificio = estadoActual.tipoEdificio;
    _etiqueta = estadoActual.etiquetaUbicacion;
  }

  @override
  void dispose() {
    _direccionCtrl.dispose();
    _detallesCtrl.dispose();
    _notasCtrl.dispose();
    super.dispose();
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

    final parametros = parametrosAsync.asData?.value;
    final tiposEdificio = parametros?.tiposEdificio ?? const <String>[];
    final etiquetas = parametros?.etiquetasUbicacion ?? const <String>[];

    final tipoActual = tiposEdificio.contains(_tipoEdificio)
        ? _tipoEdificio
        : (tiposEdificio.isNotEmpty ? tiposEdificio.first : null);
    final etiquetaActual = etiquetas.contains(_etiqueta)
        ? _etiqueta
        : (etiquetas.isNotEmpty ? etiquetas.first : null);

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
                // 1. CABECERA DE MAPA / MARCADOR GPS
                Container(
                  height: 120,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.blueGrey[50],
                    border: Border(
                      bottom: BorderSide(color: Colors.grey.shade200),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.location_on,
                        size: 34,
                        color: citasState.latitud != null
                            ? colorPrimario
                            : Colors.grey,
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton.icon(
                        onPressed: citasState.isFetchingLocation
                            ? null
                            : () => ref
                                  .read(citasProvider.notifier)
                                  .obtenerUbicacionActual(),
                        icon: citasState.isFetchingLocation
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.my_location, size: 16),
                        label: Text(
                          citasState.latitud != null
                              ? 'GPS listo (${citasState.latitud!.toStringAsFixed(4)}, ${citasState.longitud!.toStringAsFixed(4)})'
                              : 'Capturar marcador GPS',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.black87,
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. FORMULARIO DE DETALLES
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
                        decoration: _fieldDecoration('Ej: Cl. 100 #9 - 10'),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Ingresa la dirección principal'
                            : null,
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
                          'Ej: Torre 8, Apto 502, Barrio Mazurén',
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
                    if (_formKey.currentState!.validate()) {
                      ref
                          .read(citasProvider.notifier)
                          .guardarDireccion(
                            direccionPrincipal: _direccionCtrl.text.trim(),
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
