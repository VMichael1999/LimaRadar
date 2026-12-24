import 'dart:async';

import 'package:flutter_riverpod/legacy.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../core/config/app_config.dart';
import '../../../../domain/datasources/bus_datasource.dart';
import '../../../../domain/dto/bus_info_dto.dart';
import '../../../../domain/dto/stop_dto.dart';
import '../../../../domain/dto/route_path_dto.dart';
import '../../../../domain/dto/route_dto.dart';
import '../../../../domain/dto/route_eta_dto.dart';
import '../../../../domain/errors/app_failure.dart';
import '../../../../domain/rules/route_rules.dart';
import '../../../../domain/usecase/disconnect_bus_stream_usecase.dart';
import '../../../../domain/usecase/get_route_paths_usecase.dart';
import '../../../../domain/usecase/get_route_stops_usecase.dart';
import '../../../../domain/usecase/get_route_eta_usecase.dart';
import '../../../../domain/usecase/stream_buses_usecase.dart';
import '../../../../domain/usecase/update_bus_stream_query_usecase.dart';
import '../../../../infrastructure/services/bus_interpolation_service.dart';
import '../map/map_state.dart';
import '../map/map_viewmodel.dart';
import 'routes_search_viewmodel.dart';

class RouteDetailsState {
  const RouteDetailsState({
    required this.route,
    this.status = LoadStatus.idle,
    this.error,
    this.paths = const [],
    this.side = RouteSide.both,
    this.stops = const [],
    this.stopsUnavailable = false,
    this.stopsLoading = true,
    this.eta,
    this.etaLoading = false,
    this.userLocation,
    this.streamStatus = BusStreamStatus.idle,
    this.connectionLost = false,
    this.buses = const [],
    this.interpolated = const {},
    this.selectedPlate,
  });

  final RouteDto route;
  final LoadStatus status;
  final String? error;
  final List<RoutePathDto> paths;
  final RouteSide side;
  final List<StopDto> stops;

  /// Los paraderos fallaron o vinieron vacíos: la UI lo dice sin romper el
  /// mapa.
  final bool stopsUnavailable;

  /// Los paraderos aún no llegan.
  final bool stopsLoading;

  /// Próximo bus; `null` si no hay datos.
  final RouteEtaDto? eta;

  /// Se está pidiendo la próxima unidad (muestra el skeleton de la tarjeta).
  final bool etaLoading;
  final LatLng? userLocation;
  final BusStreamStatus streamStatus;
  final bool connectionLost;
  final List<BusInfoDto> buses;
  final Map<String, InterpolatedBus> interpolated;
  final String? selectedPlate;

  bool get busesVisible => streamStatus != BusStreamStatus.idle;

  List<RoutePathDto> get visiblePaths => [
    for (final r in paths)
      if (side.includes(r.side) && r.points.length >= 2) r,
  ];

  List<StopDto> get visibleStops => [
    for (final c in stops)
      if (side.includes(c.side) && c.position != null) c,
  ];

  StopDto? get nearestStop => closestStop(stops, userLocation, side: side);

  BusInfoDto? get selectedBus {
    for (final bus in buses) {
      if (bus.plate == selectedPlate) return bus;
    }
    return null;
  }

  /// Lados presentes en los datos (para deshabilitar A o B si no hay).
  Set<String> get availableSides => {
    for (final r in paths)
      if (r.side != null && r.points.length >= 2) r.side!,
  };

  RouteDetailsState copyWith({
    LoadStatus? status,
    String? error,
    bool clearError = false,
    List<RoutePathDto>? paths,
    RouteSide? side,
    List<StopDto>? stops,
    bool? stopsUnavailable,
    bool? stopsLoading,
    RouteEtaDto? eta,
    bool? etaLoading,
    bool clearEta = false,
    LatLng? userLocation,
    BusStreamStatus? streamStatus,
    bool? connectionLost,
    List<BusInfoDto>? buses,
    Map<String, InterpolatedBus>? interpolated,
    String? selectedPlate,
    bool clearSelection = false,
  }) {
    return RouteDetailsState(
      route: route,
      status: status ?? this.status,
      error: clearError ? null : (error ?? this.error),
      paths: paths ?? this.paths,
      side: side ?? this.side,
      stops: stops ?? this.stops,
      stopsUnavailable: stopsUnavailable ?? this.stopsUnavailable,
      stopsLoading: stopsLoading ?? this.stopsLoading,
      eta: clearEta ? null : (eta ?? this.eta),
      etaLoading: etaLoading ?? this.etaLoading,
      userLocation: userLocation ?? this.userLocation,
      streamStatus: streamStatus ?? this.streamStatus,
      connectionLost: connectionLost ?? this.connectionLost,
      buses: buses ?? this.buses,
      interpolated: interpolated ?? this.interpolated,
      selectedPlate: clearSelection
          ? null
          : (selectedPlate ?? this.selectedPlate),
    );
  }
}

/// Detalle de una ruta: paths, sentido, paraderos y buses de la ruta.
///
/// Usa su propio canal de buses (provider `autoDispose`), así el mapa
/// general no se mezcla con el filtro de esta ruta.
class RouteDetailsViewModel extends StateNotifier<RouteDetailsState> {
  RouteDetailsViewModel({
    required RouteDto route,
    LatLng? userLocation,
    required GetRoutePathsUseCase getPaths,
    required GetRouteStopsUseCase getStops,
    required GetRouteEtaUseCase getEta,
    required StreamBusesUseCase streamBuses,
    required UpdateBusStreamQueryUseCase updateBusStreamQuery,
    required DisconnectBusStreamUseCase disconnectBusStream,
    required BusInterpolationService interpolation,
  }) : _getPaths = getPaths,
       _getStops = getStops,
       _getEta = getEta,
       _streamBuses = streamBuses,
       _updateBusStreamQuery = updateBusStreamQuery,
       _disconnectBusStream = disconnectBusStream,
       _interpolation = interpolation,
       super(RouteDetailsState(route: route, userLocation: userLocation)) {
    _interpolation.onMarkersReady = _onMarkersReady;
  }

  final GetRoutePathsUseCase _getPaths;
  final GetRouteStopsUseCase _getStops;
  final GetRouteEtaUseCase _getEta;
  int _etaGeneration = 0;
  final StreamBusesUseCase _streamBuses;
  final UpdateBusStreamQueryUseCase _updateBusStreamQuery;
  final DisconnectBusStreamUseCase _disconnectBusStream;
  final BusInterpolationService _interpolation;
  StreamSubscription<List<BusInfoDto>>? _subscription;
  bool _mapTouching = false;
  Map<String, InterpolatedBus>? _pendingFrame;

  Future<void> load() async {
    state = state.copyWith(status: LoadStatus.loading, clearError: true);
    try {
      final paths = await _getPaths(state.route);
      if (!mounted) return;
      state = state.copyWith(status: LoadStatus.ready, paths: paths);
    } on AppFailure {
      if (!mounted) return;
      state = state.copyWith(
        status: LoadStatus.error,
        error: 'No pudimos cargar el recorrido.',
      );
      return;
    }
    unawaited(_loadStops());
    unawaited(_loadEta());
  }

  /// Los paraderos son opcionales: si fallan, la pantalla sigue con la
  /// polilínea.
  Future<void> _loadStops() async {
    try {
      final stops = await _getStops(state.route);
      if (!mounted) return;
      state = state.copyWith(
        stops: stops,
        stopsUnavailable: stops.isEmpty,
        stopsLoading: false,
      );
    } on AppFailure {
      if (mounted) {
        state = state.copyWith(stopsUnavailable: true, stopsLoading: false);
      }
    }
  }

  /// Próxima unidad desde el usuario hasta el final del recorrido del
  /// sentido elegido (Ida si es «Ambos»). Sin ubicación o sin datos no se
  /// muestra nada: nunca es un error para el usuario.
  Future<void> _loadEta() async {
    final generation = ++_etaGeneration;
    final from = state.userLocation;
    final to = _etaDestination();
    if (from == null || to == null) {
      if (state.eta != null || state.etaLoading) {
        state = state.copyWith(clearEta: true, etaLoading: false);
      }
      return;
    }
    if (state.eta == null) state = state.copyWith(etaLoading: true);
    RouteEtaDto? eta;
    try {
      eta = await _getEta(state.route, from: from, to: to);
    } on AppFailure {
      eta = null;
    }
    if (!mounted || generation != _etaGeneration) return;
    state = eta == null
        ? state.copyWith(clearEta: true, etaLoading: false)
        : state.copyWith(eta: eta, etaLoading: false);
  }

  LatLng? _etaDestination() {
    final wanted = state.side == RouteSide.b ? 'B' : 'A';
    RoutePathDto? pick;
    for (final r in state.paths) {
      if (r.points.length < 2) continue;
      if (r.side?.toUpperCase() == wanted) {
        pick = r;
        break;
      }
      pick ??= r;
    }
    return pick?.points.last;
  }

  void setSide(RouteSide side) {
    if (side == state.side) return;
    state = state.copyWith(side: side, clearSelection: true);
    requery();
    _refilter();
    unawaited(_loadEta());
  }

  // ── Buses de la ruta ───────────────────────────────────────────────

  List<BusInfoDto> _lastIncoming = const [];

  LatLng get _queryCenter =>
      routeQueryCenter(state.userLocation, [
        for (final r in state.visiblePaths) ...r.points,
      ], AppConfig.routeRadiusMeters) ??
      limaCenter;

  Future<void> showBuses() async {
    final center = _queryCenter;
    await _subscription?.cancel();
    state = state.copyWith(
      streamStatus: BusStreamStatus.loading,
      connectionLost: false,
    );
    _interpolation.start();
    final result = _streamBuses(
      latitude: center.latitude,
      longitude: center.longitude,
      radiusMeters: AppConfig.routeRadiusMeters,
      companyId: state.route.companyId,
    );
    _subscription = result.buses.listen(
      _onBuses,
      onError: (Object error) {
        if (mounted && error is BusConnectionLost) {
          state = state.copyWith(connectionLost: true);
        }
      },
    );
    try {
      await result.started;
    } catch (_) {
      if (!mounted) return;
      await _subscription?.cancel();
      _subscription = null;
      state = state.copyWith(streamStatus: BusStreamStatus.error);
    }
  }

  Future<void> hideBuses() async {
    await _subscription?.cancel();
    _subscription = null;
    _lastIncoming = const [];
    _pendingFrame = null;
    _interpolation
      ..stop()
      ..clear();
    if (!mounted) return;
    state = state.copyWith(
      streamStatus: BusStreamStatus.idle,
      connectionLost: false,
      buses: const [],
      interpolated: const {},
      clearSelection: true,
    );
    await _disconnectBusStream();
  }

  /// Re-centra la consulta (p. ej. tras volver a tener ubicación).
  void requery() {
    if (!state.busesVisible) return;
    final center = _queryCenter;
    _updateBusStreamQuery(
      latitude: center.latitude,
      longitude: center.longitude,
      radiusMeters: AppConfig.routeRadiusMeters,
      companyId: state.route.companyId,
    );
  }

  void selectBus(String plate) => state = state.copyWith(selectedPlate: plate);

  void clearSelection() {
    if (state.selectedPlate != null) {
      state = state.copyWith(clearSelection: true);
    }
  }

  void setMapTouching(bool touching) {
    if (_mapTouching == touching) return;
    _mapTouching = touching;
    if (!touching && _pendingFrame != null && mounted) {
      state = state.copyWith(interpolated: _pendingFrame);
      _pendingFrame = null;
    }
  }

  void _onBuses(List<BusInfoDto> incoming) {
    if (!mounted || !state.busesVisible) return;
    _lastIncoming = incoming;
    _refilter();
  }

  void _refilter() {
    if (!state.busesVisible) return;
    final visible = routeBuses(
      _lastIncoming,
      state.route,
      state.side,
      _queryCenter,
    );
    final ids = {for (final bus in visible) busMarkerId(bus)};
    for (final bus in visible) {
      _interpolation.updateMarkerPosition(
        busMarkerId(bus),
        LatLng(bus.latitude, bus.longitude),
      );
    }
    for (final id in _interpolation.activeIds) {
      if (!ids.contains(id)) _interpolation.removeMarker(id);
    }
    state = state.copyWith(
      buses: visible,
      streamStatus:
          state.streamStatus == BusStreamStatus.loading &&
              identical(_lastIncoming, const <BusInfoDto>[])
          ? BusStreamStatus.loading
          : BusStreamStatus.active,
      connectionLost: false,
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
    _subscription?.cancel();
    _interpolation.stop();
    _disconnectBusStream();
    super.dispose();
  }
}
