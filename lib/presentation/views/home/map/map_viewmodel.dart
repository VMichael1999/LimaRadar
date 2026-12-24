import 'dart:async';

import 'package:flutter_riverpod/legacy.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/geo/map_rules.dart';
import '../../../../domain/datasources/bus_datasource.dart';
import '../../../../domain/dto/bus_info_dto.dart';
import '../../../../domain/dto/trip_plan_dto.dart';
import '../../../../domain/rules/trip_options.dart';
import '../../../../domain/usecase/disconnect_bus_stream_usecase.dart';
import '../../../../domain/usecase/stream_buses_usecase.dart';
import '../../../../domain/usecase/update_bus_stream_query_usecase.dart';
import '../../../../infrastructure/services/bus_interpolation_service.dart';
import 'map_state.dart';

/// Centro de Lima, para cuando no hay ubicación del usuario.
const LatLng limaCenter = LatLng(-12.0464, -77.0428);

/// De dónde sale la ubicación del usuario.
abstract class LocationProvider {
  /// `null` si hay permiso y GPS. Con [request] en `false` solo comprueba
  /// (no abre el diálogo del sistema).
  Future<MapStatus?> ensurePermission({bool request = true});
  Future<LatLng> currentPosition();
}

class MapViewModel extends StateNotifier<MapState> {
  MapViewModel({
    required StreamBusesUseCase streamBuses,
    required UpdateBusStreamQueryUseCase updateBusStreamQuery,
    required DisconnectBusStreamUseCase disconnectBusStream,
    required BusInterpolationService interpolation,
    required LocationProvider location,
  }) : _streamBuses = streamBuses,
       _updateBusStreamQuery = updateBusStreamQuery,
       _disconnectBusStream = disconnectBusStream,
       _interpolation = interpolation,
       _location = location,
       super(const MapState()) {
    _interpolation.onMarkersReady = _onMarkersReady;
  }

  final StreamBusesUseCase _streamBuses;
  final UpdateBusStreamQueryUseCase _updateBusStreamQuery;
  final DisconnectBusStreamUseCase _disconnectBusStream;
  final BusInterpolationService _interpolation;
  final LocationProvider _location;
  StreamSubscription<List<BusInfoDto>>? _busSubscription;

  /// Última lista de buses: se vuelve a filtrar si cambia el viaje.
  List<BusInfoDto>? _lastIncoming;

  /// Con «Formas de llegar» abierto, solo los buses que te llevan.
  TripBusFilter? _tripFilter;
  Timer? _followTimer;

  /// Mientras hay un dedo sobre el mapa no se cambian los marcadores: cada
  /// cambio de marcador cancela el toque en curso en Google Maps (Android),
  /// y a 20 FPS el `onTap` casi nunca llega.
  bool _mapTouching = false;
  Map<String, InterpolatedBus>? _pendingFrame;

  /// Solo resuelve el GPS y muestra el mapa. No abre el canal de
  /// buses.
  ///
  /// Con [requestPermission] en `false` no vuelve a abrir el diálogo: se
  /// usa al volver a primer plano, porque cerrar el diálogo también es un
  /// «resumed» y pedirlo otra vez lo abriría en bucle.
  Future<void> init({bool requestPermission = true}) async {
    state = state.copyWith(status: MapStatus.loading);
    MapStatus? blocked;
    try {
      blocked = await _location.ensurePermission(request: requestPermission);
    } catch (_) {
      blocked = MapStatus.permissionDenied;
    }
    if (!mounted) return;
    if (blocked != null) {
      state = state.copyWith(status: blocked);
      return;
    }
    try {
      final position = await _location.currentPosition();
      if (!mounted) return;
      state = state.copyWith(
        status: MapStatus.display,
        userLocation: position,
        cameraCenter: state.cameraCenter ?? position,
      );
    } catch (_) {
      if (!mounted) return;
      // Sin posición (timeout, sin fix): el mapa se abre en Lima igual.
      state = state.copyWith(status: MapStatus.display);
    }
  }

  Future<void> retry() => init();

  /// Al volver de Ajustes: comprueba sin volver a pedir el permiso.
  Future<void> recheckPermission() async {
    final status = state.status;
    if (status != MapStatus.permissionDenied &&
        status != MapStatus.gpsDisabled) {
      return;
    }
    MapStatus? blocked;
    try {
      blocked = await _location.ensurePermission(request: false);
    } catch (_) {
      return;
    }
    if (blocked == null && mounted) await init(requestPermission: false);
  }

  /// «Elegir en el mapa»: seguir sin ubicación del usuario.
  void continueWithoutLocation() {
    state = state.copyWith(
      status: MapStatus.display,
      cameraCenter: state.cameraCenter ?? limaCenter,
    );
  }

  Future<void> refreshUserLocation() async {
    try {
      final position = await _location.currentPosition();
      if (!mounted) return;
      state = state.copyWith(userLocation: position);
      _updateZoneFlags();
    } catch (_) {}
  }

  // ── Ver / ocultar buses ────────────────────────────────────────────

  /// Abre el stream alrededor de [center] (radio 3000, todas las empresas).
  Future<void> showBuses([LatLng? center]) async {
    final query =
        center ?? state.cameraCenter ?? state.userLocation ?? limaCenter;
    _busSubscription?.cancel();
    _pendingFrame = null;
    _lastIncoming = null;
    state = state.copyWith(
      streamStatus: BusStreamStatus.loading,
      clearStreamError: true,
      connectionLost: false,
      lastQueryCenter: query,
      showSearchHere: false,
    );
    _interpolation.start();
    final result = _streamBuses(
      latitude: query.latitude,
      longitude: query.longitude,
      radiusMeters: AppConfig.defaultRadiusMeters,
    );
    _busSubscription = result.buses.listen(_onBuses, onError: _onStreamError);
    try {
      await result.started;
    } catch (_) {
      if (!mounted || !state.busesVisible) return;
      await _busSubscription?.cancel();
      _busSubscription = null;
      state = state.copyWith(
        streamStatus: BusStreamStatus.error,
        streamError: 'No pudimos conectar con el servicio de buses.',
      );
    }
  }

  /// Cierra el stream y limpia los buses, la interpolación y la selección.
  Future<void> hideBuses() async {
    await _busSubscription?.cancel();
    _busSubscription = null;
    _pendingFrame = null;
    _lastIncoming = null;
    _followTimer?.cancel();
    _interpolation
      ..stop()
      ..clear();
    if (!mounted) return;
    state = state.copyWith(
      clearFollowedRoute: true,
      streamStatus: BusStreamStatus.idle,
      clearStreamError: true,
      connectionLost: false,
      buses: const [],
      interpolated: const {},
      clearSelection: true,
      clearLastQueryCenter: true,
      showSearchHere: false,
    );
    await _disconnectBusStream();
  }

  /// «Buscar en esta zona»: re-suscribe en el centro visible.
  void searchHere() {
    final center = state.cameraCenter;
    if (center == null || !state.busesVisible) return;
    _updateBusStreamQuery(
      latitude: center.latitude,
      longitude: center.longitude,
      radiusMeters: AppConfig.defaultRadiusMeters,
    );
    state = state.copyWith(lastQueryCenter: center, showSearchHere: false);
  }

  // ── Cámara y toques ────────────────────────────────────────────────

  void onCameraMove(LatLng center) {
    // Sin estado: solo se guarda para cuando la cámara se detenga.
    _movingCenter = center;
  }

  LatLng? _movingCenter;

  void onCameraIdle() {
    final center = _movingCenter;
    if (center == null) return;
    state = state.copyWith(cameraCenter: center);
    _updateZoneFlags();
  }

  void _updateZoneFlags() {
    final center = state.cameraCenter;
    if (center == null) return;
    final searchHere =
        state.busesVisible &&
        shouldOfferSearchHere(
          lastQueryCenter: state.lastQueryCenter,
          cameraCenter: center,
        );
    final far = isFarFromUser(user: state.userLocation, cameraCenter: center);
    if (searchHere != state.showSearchHere || far != state.farFromUser) {
      state = state.copyWith(showSearchHere: searchHere, farFromUser: far);
    }
  }

  void setMapTouching(bool touching) {
    if (_mapTouching == touching) return;
    _mapTouching = touching;
    if (!touching) {
      final frame = _pendingFrame;
      _pendingFrame = null;
      if (frame != null && mounted) {
        state = state.copyWith(interpolated: frame);
      }
    }
  }

  void selectBus(String plate) {
    state = state.copyWith(selectedPlate: plate);
  }

  void clearSelection() {
    if (state.selectedPlate == null) return;
    state = state.copyWith(clearSelection: true);
  }

  // ── Destino ────────────────────────────────────────────────────────

  void confirmDestination(LatLng point, String label) {
    state = state.copyWith(destination: point, destinationLabel: label);
  }

  void clearDestination() {
    state = state.copyWith(clearDestination: true);
  }

  // ── Formas de llegar ───────────────────────────────────────────────

  /// Filtra el mapa a los buses que sirven al viaje; `null` lo quita.
  void setTripFilter(TripBusFilter? filter) {
    _tripFilter = filter;
    final followed = state.followedRoute;
    if (followed != null && !(filter?.hasRoute(followed) ?? false)) {
      _stopFollowing();
    }
    _render();
  }

  /// Pide los buses del viaje alrededor de [center] (donde se sube): abre el
  /// stream si estaba apagado o, si ya estaba abierto, vuelve a pedirlos ahí.
  /// También es «Actualizar»: sin esto, con el viaje abierto los buses
  /// seguían en la zona del usuario y la línea casi nunca entraba en los
  /// 3 km.
  Future<void> showTripBuses(LatLng center) async {
    if (!state.busesVisible || state.streamStatus == BusStreamStatus.error) {
      return showBuses(center);
    }
    _updateBusStreamQuery(
      latitude: center.latitude,
      longitude: center.longitude,
      radiusMeters: AppConfig.defaultRadiusMeters,
    );
    // «Buscando buses…» hasta la próxima lista: que se note el toque.
    state = state.copyWith(
      streamStatus: BusStreamStatus.loading,
      lastQueryCenter: center,
      showSearchHere: false,
    );
  }

  /// Busca los buses de [leg] por su código: para líneas que no están en el
  /// catálogo. Centra la
  /// consulta donde se sube y, si en [AppConfig.followedRouteWait] no llega
  /// ninguno, lo marca para decir que la línea no comparte su GPS.
  Future<void> followTripLeg(TripLegDto leg) async {
    final route = leg.routeCode;
    _followTimer?.cancel();
    state = state.copyWith(followedRoute: route, followedRouteTimedOut: false);
    await showTripBuses(leg.from.position);
    if (!mounted || state.followedRoute != route) return;
    _followTimer = Timer(AppConfig.followedRouteWait, () {
      if (mounted && state.followedRoute == route) {
        state = state.copyWith(followedRouteTimedOut: true);
      }
    });
  }

  void _stopFollowing() {
    _followTimer?.cancel();
    _followTimer = null;
    if (state.followedRoute != null) {
      state = state.copyWith(clearFollowedRoute: true);
    }
  }

  // ── Stream ─────────────────────────────────────────────────────────

  void _onStreamError(Object error) {
    if (!mounted) return;
    if (error is BusConnectionLost) {
      state = state.copyWith(connectionLost: true);
    }
  }

  void _onBuses(List<BusInfoDto> incoming) {
    if (!mounted || !state.busesVisible) return;
    _lastIncoming = incoming;
    _render();
  }

  /// Filtra la última lista y mueve los marcadores. Con un viaje abierto se
  /// filtra ANTES de recortar: si no, los 12 más cercanos de todas las
  /// empresas casi nunca incluirían la línea del viaje.
  void _render() {
    final incoming = _lastIncoming;
    if (!mounted || !state.busesVisible || incoming == null) return;
    final trip = _tripFilter;
    final origin = state.lastQueryCenter ?? state.userLocation ?? limaCenter;
    final visible = nearestFirst(
      incoming.where((bus) => trip?.matches(bus) ?? true),
      origin,
      (bus) => LatLng(bus.latitude, bus.longitude),
      max: trip == null ? AppConfig.maxMarkers : AppConfig.maxSpecificMarkers,
    );

    final activeIds = <String>{};
    for (final bus in visible) {
      final id = busMarkerId(bus);
      activeIds.add(id);
      _interpolation.updateMarkerPosition(
        id,
        LatLng(bus.latitude, bus.longitude),
      );
    }
    for (final id in _interpolation.activeIds) {
      if (!activeIds.contains(id)) _interpolation.removeMarker(id);
    }

    final selected = state.selectedPlate;
    final keepSelection =
        selected == null || visible.any((b) => b.plate == selected);
    state = state.copyWith(
      buses: visible,
      streamStatus: BusStreamStatus.active,
      connectionLost: false,
      clearSelection: !keepSelection,
    );
  }

  void _onMarkersReady(Map<String, InterpolatedBus> markers) {
    if (!mounted) return;
    if (_mapTouching) {
      _pendingFrame = markers;
      return;
    }
    if (markers.isEmpty && state.interpolated.isEmpty) return;
    state = state.copyWith(interpolated: markers);
  }

  @override
  void dispose() {
    _busSubscription?.cancel();
    _followTimer?.cancel();
    _interpolation.stop();
    _disconnectBusStream();
    super.dispose();
  }
}

String busMarkerId(BusInfoDto bus) => 'bus_${bus.plate}';
