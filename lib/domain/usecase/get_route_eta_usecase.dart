import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../dto/route_dto.dart';
import '../dto/route_eta_dto.dart';
import '../repositories/routes_repository.dart';

class GetRouteEtaUseCase {
  const GetRouteEtaUseCase(this._repository);

  final RoutesRepository _repository;

  Future<RouteEtaDto?> call(
    RouteDto route, {
    required LatLng from,
    required LatLng to,
  }) => _repository.getRouteEta(route, from: from, to: to);
}
