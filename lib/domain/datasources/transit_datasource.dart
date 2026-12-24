import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../dto/route_dto.dart';
import '../dto/route_eta_dto.dart';
import '../dto/route_path_dto.dart';
import '../dto/stop_dto.dart';
import '../dto/trip_plan_dto.dart';

/// Catálogo de rutas, recorridos, paraderos y viajes. Lanza `AppFailure`.
///
/// Para conectar un servicio propio basta con implementar este contrato y
/// cambiarlo en `home_providers.dart`.
abstract class TransitDataSource {
  Future<List<RouteDto>> getRoutes();

  Future<List<RoutePathDto>> getPaths(int routeId);

  Future<List<StopDto>> getStops(int routeId);

  /// Formas de llegar de [from] a [to].
  Future<TripPlanDto> planTrip({required LatLng from, required LatLng to});

  /// Próximo bus de la ruta [routeCode] en el paradero más cercano a [from],
  /// en el sentido que lleva a [to]. `null` si no hay datos.
  Future<RouteEtaDto?> getEta(
    String routeCode, {
    required LatLng from,
    required LatLng to,
  });
}
