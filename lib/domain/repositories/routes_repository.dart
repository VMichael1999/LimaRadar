import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../dto/route_dto.dart';
import '../dto/route_eta_dto.dart';
import '../dto/route_path_dto.dart';
import '../dto/stop_dto.dart';

/// Catálogo, recorridos, paraderos y próximo bus.
abstract class RoutesRepository {
  Future<List<RouteDto>> getRoutes();

  Future<List<RoutePathDto>> getPaths(RouteDto route);

  Future<List<StopDto>> getStops(RouteDto route);

  /// `null` si no hay datos.
  Future<RouteEtaDto?> getRouteEta(
    RouteDto route, {
    required LatLng from,
    required LatLng to,
  });
}
