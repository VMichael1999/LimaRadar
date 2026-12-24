import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../domain/datasources/transit_datasource.dart';
import '../../domain/dto/route_dto.dart';
import '../../domain/dto/route_eta_dto.dart';
import '../../domain/dto/route_path_dto.dart';
import '../../domain/dto/stop_dto.dart';
import '../../domain/repositories/routes_repository.dart';

class RoutesRepositoryImpl implements RoutesRepository {
  RoutesRepositoryImpl(this._dataSource);

  final TransitDataSource _dataSource;
  List<RouteDto>? _catalog;

  /// El catálogo casi no cambia: se guarda en memoria durante la sesión.
  @override
  Future<List<RouteDto>> getRoutes() async =>
      _catalog ??= await _dataSource.getRoutes();

  @override
  Future<List<RoutePathDto>> getPaths(RouteDto route) =>
      _dataSource.getPaths(route.id);

  @override
  Future<List<StopDto>> getStops(RouteDto route) =>
      _dataSource.getStops(route.id);

  @override
  Future<RouteEtaDto?> getRouteEta(
    RouteDto route, {
    required LatLng from,
    required LatLng to,
  }) => _dataSource.getEta(route.code ?? route.name, from: from, to: to);
}
