import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../domain/dto/bus_info_dto.dart';
import '../../../../domain/rules/route_rules.dart';
import '../../../../infrastructure/services/bus_interpolation_service.dart';

/// Arranque de la pantalla (GPS + permiso).
enum MapStatus { initial, loading, permissionDenied, gpsDisabled, display }

/// Estado del stream de buses del mapa general.
enum BusStreamStatus { idle, loading, active, error }

/// En vivo de una línea fuera del catálogo que se sigue en el mapa del viaje:
/// buscando, con buses, o sin GPS (pasó la espera sin ninguno).
enum FollowedLineLive { searching, live, noGps }

/// Línea seguida, con lo que la tarjeta de «Formas de llegar» muestra.
class FollowedLine {
  const FollowedLine(this.route, this.live, this.buses);

  /// Código tal como lo trae el viaje (p. ej. `D90`).
  final String route;
  final FollowedLineLive live;
  final int buses;

  bool isFor(String code) =>
      normalizeRouteCode(code) == normalizeRouteCode(route);
}

class MapState {
  const MapState({
    this.status = MapStatus.initial,
    this.userLocation,
    this.streamStatus = BusStreamStatus.idle,
    this.streamError,
    this.connectionLost = false,
    this.buses = const [],
    this.interpolated = const {},
    this.selectedPlate,
    this.lastQueryCenter,
    this.cameraCenter,
    this.showSearchHere = false,
    this.farFromUser = false,
    this.destination,
    this.destinationLabel,
    this.followedRoute,
    this.followedRouteTimedOut = false,
  });

  final MapStatus status;
  final LatLng? userLocation;
  final BusStreamStatus streamStatus;
  final String? streamError;

  /// Se cortó la conexión y se está reconectando.
  final bool connectionLost;
  final List<BusInfoDto> buses;
  final Map<String, InterpolatedBus> interpolated;
  final String? selectedPlate;

  /// Centro de la última suscripción («Ver buses» o «Buscar en esta zona»).
  final LatLng? lastQueryCenter;
  final LatLng? cameraCenter;
  final bool showSearchHere;
  final bool farFromUser;

  /// Destino confirmado.
  final LatLng? destination;
  final String? destinationLabel;

  /// Línea de un tramo del viaje que está fuera del catálogo y cuyos buses
  /// se buscan solo por código (p. ej. `D90`).
  final String? followedRoute;

  /// Pasó la espera sin que llegara ningún bus de [followedRoute]: la
  /// línea no comparte su GPS.
  final bool followedRouteTimedOut;

  /// Buses en el mapa cuyo código es [followedRoute].
  int get followedRouteBusCount {
    final code = normalizeRouteCode(followedRoute);
    if (code.isEmpty) return 0;
    return buses.where((b) => normalizeRouteCode(b.routeCode) == code).length;
  }

  FollowedLine? get followedLine {
    final route = followedRoute;
    if (route == null) return null;
    final buses = followedRouteBusCount;
    final live = buses > 0
        ? FollowedLineLive.live
        : followedRouteTimedOut
        ? FollowedLineLive.noGps
        : FollowedLineLive.searching;
    return FollowedLine(route, live, buses);
  }

  bool get busesVisible => streamStatus != BusStreamStatus.idle;

  BusInfoDto? get selectedBus {
    final plate = selectedPlate;
    if (plate == null) return null;
    for (final bus in buses) {
      if (bus.plate == plate) return bus;
    }
    return null;
  }

  MapState copyWith({
    MapStatus? status,
    LatLng? userLocation,
    BusStreamStatus? streamStatus,
    String? streamError,
    bool clearStreamError = false,
    bool? connectionLost,
    List<BusInfoDto>? buses,
    Map<String, InterpolatedBus>? interpolated,
    String? selectedPlate,
    bool clearSelection = false,
    LatLng? lastQueryCenter,
    bool clearLastQueryCenter = false,
    LatLng? cameraCenter,
    bool? showSearchHere,
    bool? farFromUser,
    LatLng? destination,
    String? destinationLabel,
    bool clearDestination = false,
    String? followedRoute,
    bool? followedRouteTimedOut,
    bool clearFollowedRoute = false,
  }) {
    return MapState(
      status: status ?? this.status,
      userLocation: userLocation ?? this.userLocation,
      streamStatus: streamStatus ?? this.streamStatus,
      streamError: clearStreamError ? null : (streamError ?? this.streamError),
      connectionLost: connectionLost ?? this.connectionLost,
      buses: buses ?? this.buses,
      interpolated: interpolated ?? this.interpolated,
      selectedPlate: clearSelection
          ? null
          : (selectedPlate ?? this.selectedPlate),
      lastQueryCenter: clearLastQueryCenter
          ? null
          : (lastQueryCenter ?? this.lastQueryCenter),
      cameraCenter: cameraCenter ?? this.cameraCenter,
      showSearchHere: showSearchHere ?? this.showSearchHere,
      farFromUser: farFromUser ?? this.farFromUser,
      destination: clearDestination ? null : (destination ?? this.destination),
      destinationLabel: clearDestination
          ? null
          : (destinationLabel ?? this.destinationLabel),
      followedRoute: clearFollowedRoute
          ? null
          : (followedRoute ?? this.followedRoute),
      followedRouteTimedOut:
          !clearFollowedRoute &&
          (followedRouteTimedOut ?? this.followedRouteTimedOut),
    );
  }
}
