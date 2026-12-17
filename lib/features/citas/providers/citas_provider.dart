import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../catalogos/data/catalogos_repository.dart';
import '../data/citas_repository.dart';

/// Estado inmutable del flujo de Cotización, Dirección y Solicitud de Cita.
class CitasState {
  final bool isLoading;
  final bool isFetchingLocation;
  final bool isCotizando;
  final double? latitud;
  final double? longitud;

  // --- DATOS ESTRUCTURADOS DE LA DIRECCIÓN ---
  final String direccionPrincipal;
  final String tipoEdificio;
  final String otrosDetalles;
  final String etiquetaUbicacion;
  final String notasOperador;

  // --- COBERTURA, PAGO Y COTIZACIÓN OFICIAL ---
  final Ciudad? ciudadSeleccionada;
  final MedioPago? medioPagoSeleccionado;
  final CotizacionCita? cotizacionActual;
  final String? errorCotizacion;

  final String? error;
  final RespuestaCita? citaConfirmada;

  CitasState({
    this.isLoading = false,
    this.isFetchingLocation = false,
    this.isCotizando = false,
    this.latitud,
    this.longitud,
    this.direccionPrincipal = '',
    this.tipoEdificio = 'Residencia',
    this.otrosDetalles = '',
    this.etiquetaUbicacion = 'Casa',
    this.notasOperador = '',
    this.ciudadSeleccionada,
    this.medioPagoSeleccionado,
    this.cotizacionActual,
    this.errorCotizacion,
    this.error,
    this.citaConfirmada,
  });

  bool get tieneDireccion => direccionPrincipal.trim().isNotEmpty;

  String get direccionCompleta {
    final partes = <String>[
      if (direccionPrincipal.trim().isNotEmpty) direccionPrincipal.trim(),
      if (tipoEdificio.isNotEmpty) '($tipoEdificio)',
      if (otrosDetalles.trim().isNotEmpty) otrosDetalles.trim(),
      if (notasOperador.trim().isNotEmpty) 'Nota: ${notasOperador.trim()}',
    ];
    return partes.join(' - ');
  }

  CitasState copyWith({
    bool? isLoading,
    bool? isFetchingLocation,
    bool? isCotizando,
    double? latitud,
    double? longitud,
    String? direccionPrincipal,
    String? tipoEdificio,
    String? otrosDetalles,
    String? etiquetaUbicacion,
    String? notasOperador,
    Ciudad? ciudadSeleccionada,
    MedioPago? medioPagoSeleccionado,
    CotizacionCita? cotizacionActual,
    String? errorCotizacion,
    String? error,
    RespuestaCita? citaConfirmada,
    bool clearError = false,
    bool clearErrorCotizacion = false,
    bool clearCotizacion = false,
  }) {
    return CitasState(
      isLoading: isLoading ?? this.isLoading,
      isFetchingLocation: isFetchingLocation ?? this.isFetchingLocation,
      isCotizando: isCotizando ?? this.isCotizando,
      latitud: latitud ?? this.latitud,
      longitud: longitud ?? this.longitud,
      direccionPrincipal: direccionPrincipal ?? this.direccionPrincipal,
      tipoEdificio: tipoEdificio ?? this.tipoEdificio,
      otrosDetalles: otrosDetalles ?? this.otrosDetalles,
      etiquetaUbicacion: etiquetaUbicacion ?? this.etiquetaUbicacion,
      notasOperador: notasOperador ?? this.notasOperador,
      ciudadSeleccionada: ciudadSeleccionada ?? this.ciudadSeleccionada,
      medioPagoSeleccionado:
          medioPagoSeleccionado ?? this.medioPagoSeleccionado,
      cotizacionActual: clearCotizacion
          ? null
          : (cotizacionActual ?? this.cotizacionActual),
      errorCotizacion: clearErrorCotizacion
          ? null
          : (errorCotizacion ?? this.errorCotizacion),
      error: clearError ? null : (error ?? this.error),
      citaConfirmada: citaConfirmada ?? this.citaConfirmada,
    );
  }
}

/// Notifier que gestiona GPS, dirección, ciudad, cotización oficial y envío de citas.
///
/// Contexto: App Cliente - Flujo completo de solicitud de Cita.
/// Reglas UI/Negocio: Obtiene desglose oficial desde POST /Citas/cotizar y nunca envía precios.
class CitasNotifier extends Notifier<CitasState> {
  @override
  CitasState build() => CitasState();

  void guardarDireccion({
    required String direccionPrincipal,
    required String tipoEdificio,
    required String otrosDetalles,
    required String etiquetaUbicacion,
    required String notasOperador,
  }) {
    state = state.copyWith(
      direccionPrincipal: direccionPrincipal,
      tipoEdificio: tipoEdificio,
      otrosDetalles: otrosDetalles,
      etiquetaUbicacion: etiquetaUbicacion,
      notasOperador: notasOperador,
      clearError: true,
    );
  }

  void seleccionarCiudad(Ciudad ciudad) {
    state = state.copyWith(ciudadSeleccionada: ciudad, clearError: true);
  }

  void seleccionarMetodoPago(MedioPago medio) {
    state = state.copyWith(medioPagoSeleccionado: medio, clearError: true);
  }

  Future<void> obtenerUbicacionActual() async {
    state = state.copyWith(isFetchingLocation: true, clearError: true);

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        state = state.copyWith(
          isFetchingLocation: false,
          error: 'Activa el GPS de tu dispositivo para capturar tu ubicación.',
        );
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          state = state.copyWith(
            isFetchingLocation: false,
            error: 'Permiso de ubicación denegado.',
          );
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        state = state.copyWith(
          isFetchingLocation: false,
          error: 'Permiso de ubicación bloqueado. Habilítalo desde los ajustes del dispositivo.',
        );
        return;
      }

      final posicion = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      state = state.copyWith(
        isFetchingLocation: false,
        latitud: posicion.latitude,
        longitud: posicion.longitude,
      );
    } catch (e) {
      state = state.copyWith(
        isFetchingLocation: false,
        error: 'Error al obtener GPS: $e',
      );
    }
  }

  /// Consulta la cotización oficial desde el Backend para mostrar el desglose real antes de confirmar.
  Future<void> cotizarServicio({
    required int actividadId,
    required DateTime fechaProgramada,
    int? ciudadId,
  }) async {
    state = state.copyWith(isCotizando: true, clearErrorCotizacion: true);

    try {
      final repository = ref.read(citasRepositoryProvider);
      final cotizacion = await repository.cotizarCita(
        actividadId: actividadId,
        fechaProgramada: fechaProgramada,
        ciudadId: ciudadId ?? state.ciudadSeleccionada?.id,
      );

      state = state.copyWith(
        isCotizando: false,
        cotizacionActual: cotizacion,
        clearErrorCotizacion: true,
      );
    } catch (e) {
      state = state.copyWith(
        isCotizando: false,
        clearCotizacion: true,
        errorCotizacion: e.toString().replaceAll('Exception: ', ''),
      );
    }
  }

  /// Envía la cita (única o recurrente) al backend con respuestas dinámicas y consentimiento Ley 1581.
  Future<bool> solicitarCita({
    required int actividadId,
    required DateTime fechaProgramada,
    List<RespuestaCampoInput>? respuestasCampos,
    bool aceptaTratamientoDatosSensibles = false,
    List<DateTime>? fechasAdicionales,
  }) async {
    if (!state.tieneDireccion) {
      state = state.copyWith(
        error: 'Agrega los detalles de tu dirección antes de continuar.',
      );
      return false;
    }
    if (state.medioPagoSeleccionado == null) {
      state = state.copyWith(error: 'Selecciona un método de pago disponible.');
      return false;
    }
    if (state.latitud == null || state.longitud == null) {
      state = state.copyWith(
        error: 'Captura tu ubicación GPS en "Detalles de la dirección".',
      );
      return false;
    }

    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final repository = ref.read(citasRepositoryProvider);
      final respuesta = await repository.solicitarCita(
        actividadId: actividadId,
        fechaProgramada: fechaProgramada,
        direccionServicio: state.direccionCompleta,
        latitudServicio: state.latitud!,
        longitudServicio: state.longitud!,
        latitudSolicitud: state.latitud!,
        longitudSolicitud: state.longitud!,
        medioPagoId: state.medioPagoSeleccionado!.id,
        ciudadId: state.ciudadSeleccionada?.id,
        respuestasCampos: respuestasCampos,
        aceptaTratamientoDatosSensibles: aceptaTratamientoDatosSensibles,
        fechasAdicionales: fechasAdicionales,
      );

      state = state.copyWith(isLoading: false, citaConfirmada: respuesta);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    }
  }
}

final citasProvider = NotifierProvider<CitasNotifier, CitasState>(() {
  return CitasNotifier();
});
