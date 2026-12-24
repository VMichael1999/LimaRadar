import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/format/format.dart';
import '../../../core/geo/geo_utils.dart';
import '../../../domain/dto/bus_info_dto.dart';
import '../../../domain/dto/route_path_dto.dart';
import '../../../domain/dto/stop_dto.dart';
import 'demo_data.dart';

/// Un sentido de una ruta de ejemplo.
class DemoDirection {
  DemoDirection(this.route, this.side)
    : path = side == 'A' ? route.path : route.path.reversed.toList();

  final DemoRoute route;

  /// `A` (ida) o `B` (vuelta).
  final String side;
  final List<LatLng> path;

  late final double meters = pathLengthMeters(path);

  late final List<StopDto> stops = () {
    final names = side == 'A' ? route.stops : route.stops.reversed.toList();
    return [
      for (final (i, name) in names.indexed)
        StopDto(
          id: route.id * 100 + (side == 'A' ? i : i + 50),
          name: name,
          position: pointAtDistance(path, stopMeters(i)),
          side: side,
          order: i + 1,
          scheduledTime: formatClock(DateTime(2025, 1, 1, 6).add(stopGap * i)),
        ),
    ];
  }();

  static const stopGap = Duration(minutes: 5);

  /// Metros desde el inicio del recorrido hasta el paradero [index].
  double stopMeters(int index) => meters * index / (route.stops.length - 1);

  RoutePathDto get dto => RoutePathDto(
    id: route.id * 10 + (side == 'A' ? 1 : 2),
    side: side,
    points: path,
  );
}

/// Buses de ejemplo, que recorren su ruta de ida y vuelta sin parar.
///
/// Su posición depende solo de la hora: el mapa, el detalle de la ruta y las
/// llegadas ven los mismos buses en el mismo sitio.
class DemoFleet {
  DemoFleet({DateTime Function() now = DateTime.now}) : _now = now;

  final DateTime Function() _now;

  static final Map<int, List<DemoDirection>> _directions = {
    for (final route in demoRoutes)
      route.id: [DemoDirection(route, 'A'), DemoDirection(route, 'B')],
  };

  static final DateTime _epoch = DateTime.utc(2025);

  static List<DemoDirection> directionsOf(DemoRoute route) =>
      _directions[route.id]!;

  /// Metros que lleva recorridos [bus] en su sentido actual.
  ({DemoDirection direction, double meters}) locate(
    DemoRoute route,
    DemoBus bus,
  ) {
    final [there, back] = directionsOf(route);
    final loop = there.meters * 2;
    final seconds = _now().toUtc().difference(_epoch).inMilliseconds / 1000;
    final at = (bus.start * loop + seconds * route.speedKmh / 3.6) % loop;
    return at < there.meters
        ? (direction: there, meters: at)
        : (direction: back, meters: at - there.meters);
  }

  /// Todos los buses en su posición de ahora.
  List<BusInfoDto> buses() => [
    for (final route in demoRoutes)
      for (final bus in route.buses) _toDto(route, bus),
  ];

  BusInfoDto _toDto(DemoRoute route, DemoBus bus) {
    final at = locate(route, bus);
    final position = pointAtDistance(at.direction.path, at.meters);
    return BusInfoDto(
      plate: bus.plate,
      latitude: position.latitude,
      longitude: position.longitude,
      companyId: route.company.id,
      companyName: route.company.alias,
      routeCode: route.code,
      side: at.direction.side,
      speed: route.speedKmh,
      fleetNumber: bus.fleetNumber,
      seats: 40,
      reportedAt: formatClock(_now()),
    );
  }
}
