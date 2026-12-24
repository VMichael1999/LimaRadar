import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../dto/route_eta_dto.dart';
import '../dto/trip_plan_dto.dart';

/// Formas de llegar y próximo bus de un tramo.
abstract class TripPlanRepository {
  Future<TripPlanDto> plan({required LatLng from, required LatLng to});

  /// Próximo bus del tramo donde se sube; `null` sin datos.
  Future<RouteEtaDto?> legEta(TripLegDto leg);
}
