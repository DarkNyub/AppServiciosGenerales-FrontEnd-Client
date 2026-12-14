import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../catalogos/data/catalogos_repository.dart';

import '../data/citas_repository.dart';

/// Estado inmutable del flujo de Solicitud de Cita y Dirección
class CitasState {
  final bool isLoading;
  final bool isFetchingLocation;
  final double? latitud;
  final double? longitud;

  // --- DATOS ESTRUCTURADOS DE LA DIRECCIÓN ---
  final String direccionPrincipal;
  final String tipoEdificio;
  final String otrosDetalles;
  final String etiquetaUbicacion; // 'Casa', 'Oficina', 'Otro'
  final String notasOperador;
  final MedioPago? medioPagoSeleccionado;

  final String? error;
  final RespuestaCita? citaConfirmada;

  CitasState({
    this.isLoading = false,
    this.isFetchingLocation = false,
    this.latitud,
    this.longitud,
    this.direccionPrincipal = '',
    this.tipoEdificio = 'Residencia',
    this.otrosDetalles = '',
    this.etiquetaUbicacion = 'Casa',
    this.notasOperador = '',
    this.medioPagoSeleccionado,
    this.error,
    this.citaConfirmada,
  });

  /// Indica si el usuario ya completó al menos la dirección principal
  bool get tieneDireccion => direccionPrincipal.trim().isNotEmpty;

  /// Ensambla la dirección completa para enviarla al campo DireccionServicio del backend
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
    double? latitud,
    double? longitud,
    String? direccionPrincipal,
    String? tipoEdificio,
    String? otrosDetalles,
    String? etiquetaUbicacion,
    String? notasOperador,
    MedioPago? medioPagoSeleccionado,
    String? error,
    RespuestaCita? citaConfirmada,
    bool clearError = false,
  }) {
    return CitasState(
      isLoading: isLoading ?? this.isLoading,
      isFetchingLocation: isFetchingLocation ?? this.isFetchingLocation,
      latitud: latitud ?? this.latitud,
      longitud: longitud ?? this.longitud,
      direccionPrincipal: direccionPrincipal ?? this.direccionPrincipal,
      tipoEdificio: tipoEdificio ?? this.tipoEdificio,
      otrosDetalles: otrosDetalles ?? this.otrosDetalles,
      etiquetaUbicacion: etiquetaUbicacion ?? this.etiquetaUbicacion,
      notasOperador: notasOperador ?? this.notasOperador,
      medioPagoSeleccionado:
          medioPagoSeleccionado ?? this.medioPagoSeleccionado,
      error: clearError ? null : (error ?? this.error),
      citaConfirmada: citaConfirmada ?? this.citaConfirmada,
    );
  }
}

/// Notifier que gestiona el GPS, los detalles de dirección y el envío de citas
class CitasNotifier extends Notifier<CitasState> {
  @override
  CitasState build() => CitasState();

  /// Guarda los datos editados desde la pantalla de Detalles de la Dirección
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

  /// Actualiza el método de pago seleccionado
  void seleccionarMetodoPago(MedioPago medioPago) {
    state = state.copyWith(medioPagoSeleccionado: medioPago, clearError: true);
  }

  /// Solicita permisos y captura la ubicación GPS actual del dispositivo
  Future<void> obtenerUbicacionActual() async {
    state = state.copyWith(isFetchingLocation: true, clearError: true);

    try {
      final servicioHabilitado = await Geolocator.isLocationServiceEnabled();
      if (!servicioHabilitado) {
        throw Exception('Los servicios de ubicación (GPS) están desactivados.');
      }

      LocationPermission permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) {
        permiso = await Geolocator.requestPermission();
        if (permiso == LocationPermission.denied) {
          throw Exception('Permiso de ubicación denegado.');
        }
      }

      if (permiso == LocationPermission.deniedForever) {
        throw Exception(
          'El permiso de ubicación fue bloqueado permanentemente.',
        );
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
        error: e.toString().replaceAll('Exception: ', ''),
      );
    }
  }

  /// Envía la cita al backend con la dirección ensamblada, GPS y JSON de auditoría de precio
  Future<bool> solicitarCita({
    required int actividadId,
    required DateTime fechaProgramada,
    required int precioBase,
    int recargoTransporte = 15000,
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
      final desglose = DesglosePrecio(
        precioBase: precioBase,
        recargoTransporte: recargoTransporte,
      );

      final repository = ref.read(citasRepositoryProvider);
      final respuesta = await repository.solicitarCita(
        actividadId: actividadId,
        fechaProgramada: fechaProgramada,
        direccionServicio: state.direccionCompleta,
        latitudServicio: state.latitud!,
        longitudServicio: state.longitud!,
        latitudSolicitud: state.latitud!,
        longitudSolicitud: state.longitud!,
        desglosePrecio: desglose,
        medioPagoId: state.medioPagoSeleccionado!.id,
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
