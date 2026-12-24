import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../domain/datasources/transit_datasource.dart';
import '../../domain/dto/route_eta_dto.dart';
import '../../domain/dto/trip_plan_dto.dart';
import '../../domain/errors/app_failure.dart';
import '../../domain/repositories/trip_plan_repository.dart';

class TripPlanRepositoryImpl implements TripPlanRepository {
  TripPlanRepositoryImpl(this._dataSource);

  final TransitDataSource _dataSource;

  @override
  Future<TripPlanDto> plan({required LatLng from, required LatLng to}) =>
      _dataSource.planTrip(from: from, to: to);

  @override
  Future<RouteEtaDto?> legEta(TripLegDto leg) async {
    if (!leg.isBus) return null;
    try {
      return await _dataSource.getEta(
        leg.routeCode,
        from: leg.from.position,
        to: leg.to.position,
      );
    } on AppFailure {
      // La hora del próximo bus es un extra: si falla, no se muestra.
      return null;
    }
  }
}
