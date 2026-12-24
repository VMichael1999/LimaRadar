import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/geo/geo_utils.dart';
import '../../../domain/datasources/transit_datasource.dart';
import '../../../domain/dto/route_dto.dart';
import '../../../domain/dto/route_eta_dto.dart';
import '../../../domain/dto/route_path_dto.dart';
import '../../../domain/dto/stop_dto.dart';
import '../../../domain/dto/trip_plan_dto.dart';
import 'demo_data.dart';
import 'demo_fleet.dart';

/// Catálogo, recorridos, paraderos y viajes de ejemplo, sin red.
class DemoTransitDataSource implements TransitDataSource {
  DemoTransitDataSource({
    DemoFleet? fleet,
    this.latency = const Duration(milliseconds: 500),
  }) : _fleet = fleet ?? DemoFleet();

  final DemoFleet _fleet;

  /// Demora simulada, para que se vean los estados de carga.
  final Duration latency;

  /// Lo más que se camina hasta un paradero o entre dos buses.
  static const double _maxWalkMeters = 1500;
  static const double _maxTransferMeters = 400;

  /// Solo a pie, si ningún bus sirve y queda cerca.
  static const double _maxWalkOnlyMeters = 3000;

  static List<DemoDirection> _directionsById(int routeId) => [
    for (final route in demoRoutes)
      if (route.id == routeId) ...DemoFleet.directionsOf(route),
  ];

  @override
  Future<List<RouteDto>> getRoutes() async {
    await Future<void>.delayed(latency);
    return [
      for (final route in demoRoutes)
        if (route.inCatalog)
          RouteDto(
            id: route.id,
            companyId: route.company.id,
            companyName: route.company.name,
            companyAlias: route.company.alias,
            name: route.name,
            code: route.code,
            endpoints: '${route.from} - ${route.to}',
          ),
    ];
  }

  @override
  Future<List<RoutePathDto>> getPaths(int routeId) async {
    await Future<void>.delayed(latency);
    return [for (final d in _directionsById(routeId)) d.dto];
  }

  @override
  Future<List<StopDto>> getStops(int routeId) async {
    await Future<void>.delayed(latency);
    return [for (final d in _directionsById(routeId)) ...d.stops];
  }

  @override
  Future<RouteEtaDto?> getEta(
    String routeCode, {
    required LatLng from,
    required LatLng to,
  }) async {
    await Future<void>.delayed(latency);
    final route = demoRoutes
        .where((r) => r.code == routeCode && r.inCatalog)
        .firstOrNull;
    if (route == null) return null;
    for (final direction in DemoFleet.directionsOf(route)) {
      final board = _nearestStop(direction, from);
      if (board >= _nearestStop(direction, to)) continue;
      return _nextArrival(route, direction, board);
    }
    return null;
  }

  RouteEtaDto? _nextArrival(
    DemoRoute route,
    DemoDirection direction,
    int board,
  ) {
    ({DemoBus bus, double minutes})? best;
    for (final bus in route.buses) {
      final at = _fleet.locate(route, bus);
      // En el otro sentido, antes tiene que terminar su recorrido y volver.
      final toTurn = at.direction.side == direction.side ? 0 : direction.meters;
      final left =
          (toTurn + direction.stopMeters(board) - at.meters) %
          (direction.meters * 2);
      final minutes = left / (route.speedKmh * 1000 / 60);
      if (best == null || minutes < best.minutes) {
        best = (bus: bus, minutes: minutes);
      }
    }
    if (best == null) return null;
    final stop = direction.stops[board];
    return RouteEtaDto(
      minutes: best.minutes,
      stopName: stop.name,
      position: stop.position,
      side: direction.side,
      plate: best.bus.plate,
    );
  }

  @override
  Future<TripPlanDto> planTrip({
    required LatLng from,
    required LatLng to,
  }) async {
    await Future<void>.delayed(latency);
    final directions = [
      for (final route in demoRoutes) ...DemoFleet.directionsOf(route),
    ];
    final itineraries = <TripItineraryDto>[
      for (final d in directions) ?_direct(d, from, to),
      for (final first in directions)
        for (final second in directions)
          if (first.route.id != second.route.id)
            ?_withTransfer(first, second, from, to),
    ];
    if (itineraries.isEmpty && distanceMeters(from, to) <= _maxWalkOnlyMeters) {
      itineraries.add(
        TripItineraryDto([
          _walk(_place('Tu ubicación', from), _place('Destino', to)),
        ]),
      );
    }
    return TripPlanDto(itineraries);
  }

  static TripItineraryDto? _direct(DemoDirection d, LatLng from, LatLng to) {
    final board = _nearestStop(d, from);
    final alight = _nearestStop(d, to);
    if (board >= alight || !_walkable(d, board, from, alight, to)) return null;
    return _itinerary(from, to, [_ride(d, board, alight)]);
  }

  static TripItineraryDto? _withTransfer(
    DemoDirection first,
    DemoDirection second,
    LatLng from,
    LatLng to,
  ) {
    final board = _nearestStop(first, from);
    final alight = _nearestStop(second, to);
    if (distanceMeters(from, first.stops[board].position!) > _maxWalkMeters ||
        distanceMeters(to, second.stops[alight].position!) > _maxWalkMeters) {
      return null;
    }
    // Primer paradero desde el que se alcanza el otro bus.
    for (var i = board + 1; i < first.stops.length; i++) {
      final change = first.stops[i].position!;
      final j = _nearestStop(second, change);
      if (j < alight &&
          distanceMeters(change, second.stops[j].position!) <=
              _maxTransferMeters) {
        return _itinerary(from, to, [
          _ride(first, board, i),
          _ride(second, j, alight),
        ]);
      }
    }
    return null;
  }

  static bool _walkable(
    DemoDirection d,
    int board,
    LatLng from,
    int alight,
    LatLng to,
  ) =>
      distanceMeters(from, d.stops[board].position!) <= _maxWalkMeters &&
      distanceMeters(to, d.stops[alight].position!) <= _maxWalkMeters;

  /// Une los tramos en bus [rides] con sus caminatas.
  static TripItineraryDto _itinerary(
    LatLng from,
    LatLng to,
    List<TripLegDto> rides,
  ) {
    final legs = <TripLegDto>[];
    var at = _place('Tu ubicación', from);
    for (final ride in rides) {
      if (distanceMeters(at.position, ride.from.position) > 1) {
        legs.add(_walk(at, ride.from));
      }
      legs.add(ride);
      at = ride.to;
    }
    legs.add(_walk(at, _place('Destino', to)));
    return TripItineraryDto(legs);
  }

  static TripPlaceDto _place(String name, LatLng position) =>
      TripPlaceDto(name: name, position: position);

  static TripLegDto _walk(TripPlaceDto from, TripPlaceDto to) =>
      TripLegDto(mode: TripLegMode.walk, from: from, to: to);

  static TripLegDto _ride(DemoDirection d, int board, int alight) {
    final route = d.route;
    final ends = d.side == 'A'
        ? (route.from, route.to)
        : (route.to, route.from);
    return TripLegDto(
      mode: TripLegMode.bus,
      from: _place(d.stops[board].name, d.stops[board].position!),
      to: _place(d.stops[alight].name, d.stops[alight].position!),
      points: subPath(d.path, d.stopMeters(board), d.stopMeters(alight)),
      routeShortName: route.code,
      routeName: '${ends.$1} → ${ends.$2}',
      agencyName: route.company.alias,
    );
  }

  static int _nearestStop(DemoDirection d, LatLng point) {
    final nearest = nearestWithin(
      d.stops.indexed,
      point,
      (stop) => stop.$2.position!,
      double.infinity,
    );
    return nearest!.item.$1;
  }
}
