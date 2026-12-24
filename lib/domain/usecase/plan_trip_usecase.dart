import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../dto/trip_plan_dto.dart';
import '../dto/route_eta_dto.dart';
import '../repositories/trip_plan_repository.dart';
import '../rules/trip_options.dart';

/// Formas de llegar ya agrupadas y ordenadas (ver [buildTripOptions]).
class PlanTripUseCase {
  const PlanTripUseCase(this._repository);

  final TripPlanRepository _repository;

  Future<List<TripOption>> call({
    required LatLng from,
    required LatLng to,
  }) async => buildTripOptions(await _repository.plan(from: from, to: to));
}

class GetLegEtaUseCase {
  const GetLegEtaUseCase(this._repository);

  final TripPlanRepository _repository;

  Future<RouteEtaDto?> call(TripLegDto leg) => _repository.legEta(leg);
}
