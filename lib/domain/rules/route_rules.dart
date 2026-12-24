import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../core/config/app_config.dart';
import '../../core/geo/geo_utils.dart';
import '../../core/geo/map_rules.dart';
import '../dto/bus_info_dto.dart';
import '../dto/stop_dto.dart';
import '../dto/route_dto.dart';

/// Sentido elegido en el detalle de ruta.
enum RouteSide {
  a('A'),
  b('B'),
  both(null);

  const RouteSide(this.code);

  /// `A`/`B`, como en `BusInfoDto.side`; `null` = ambos.
  final String? code;

  bool includes(String? side) =>
      code == null || (side?.trim().toUpperCase() == code);
}

String normalizeRouteCode(String? value) => (value ?? '').trim().toUpperCase();

extension RouteDtoBusMatching on RouteDto {
  /// Un bus es de esta ruta si coinciden la empresa y el código.
  bool matchesBus(BusInfoDto bus) {
    if (bus.companyId != companyId) return false;
    final busRoute = normalizeRouteCode(bus.routeCode);
    if (busRoute.isEmpty) return false;
    final codes = {normalizeRouteCode(code), normalizeRouteCode(name)}
      ..remove('');
    return codes.contains(busRoute);
  }
}

/// Paradero más cercano a [user] entre los del lado elegido; `null` si no hay.
StopDto? closestStop(
  List<StopDto> stops,
  LatLng? user, {
  RouteSide side = RouteSide.both,
}) => nearestWithin(
  stops.where((c) => c.position != null && side.includes(c.side)),
  user,
  (stop) => stop.position!,
  double.infinity,
)?.item;

/// Nombre de un paradero sin el lado, si lo trae pegado al final
/// («La Fuente B» en la vuelta): el sentido ya se ve en la cabecera.
String stopNameWithoutSide(String name, String side) {
  final trimmed = name.trim();
  if (!trimmed.toUpperCase().endsWith(' ${side.toUpperCase()}')) return trimmed;
  return trimmed.substring(0, trimmed.length - side.length - 1).trimRight();
}

/// Filtra los buses de la ruta: coincidencia empresa+ruta, lado elegido y
/// como máximo [max] (15), los más cercanos a [origin].
List<BusInfoDto> routeBuses(
  Iterable<BusInfoDto> incoming,
  RouteDto route,
  RouteSide side,
  LatLng origin, {
  int max = AppConfig.maxSpecificMarkers,
}) {
  return nearestFirst(
    incoming.where((bus) => route.matchesBus(bus) && side.includes(bus.side)),
    origin,
    (bus) => LatLng(bus.latitude, bus.longitude),
    max: max,
  );
}

/// Centro de la suscripción de buses de una ruta: el usuario si
/// la ruta pasa a menos de [radiusMeters]; si no, el punto de la ruta más
/// cercano a él (así «Ver buses de esta ruta» no queda vacío por estar
/// lejos). Sin usuario: el punto medio del recorrido.
LatLng? routeQueryCenter(
  LatLng? user,
  List<LatLng> routePoints,
  int radiusMeters,
) {
  if (routePoints.isEmpty) return user;
  if (user == null) return routePoints[routePoints.length ~/ 2];
  var nearest = routePoints.first;
  var best = double.infinity;
  for (final point in routePoints) {
    final d = distanceMeters(user, point);
    if (d < best) {
      best = d;
      nearest = point;
    }
  }
  return best <= radiusMeters ? user : nearest;
}
