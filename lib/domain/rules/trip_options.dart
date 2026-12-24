import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../core/geo/geo_utils.dart';
import '../dto/bus_info_dto.dart';
import '../dto/trip_plan_dto.dart';
import '../dto/route_dto.dart';
import 'route_rules.dart';

/// Velocidad a pie para estimar minutos: 80 m/min (4,8 km/h).
const double walkMetersPerMinute = 80;

int walkMinutes(double meters) =>
    meters <= 0 ? 0 : (meters / walkMetersPerMinute).ceil().clamp(1, 999);

/// Una forma de llegar: el mejor itinerario de su secuencia de buses.
class TripOption {
  const TripOption(this.itinerary);

  final TripItineraryDto itinerary;

  List<TripLegDto> get legs => itinerary.legs;
  List<TripLegDto> get busLegs => itinerary.busLegs;
  int get transfers => itinerary.transfers;
  double get walkMeters => itinerary.walkMeters;
  double get busMeters => itinerary.busMeters;
  bool get walkOnly => busLegs.isEmpty;

  /// Primera parada donde se sube y última donde se baja.
  TripPlaceDto? get boardAt => walkOnly ? null : busLegs.first.from;
  TripPlaceDto? get alightAt => walkOnly ? null : busLegs.last.to;
}

/// Agrupa por secuencia de buses (se queda con el de menos caminata),
/// ordena por transbordos y luego por caminata, y devuelve hasta [max].
/// «Solo a pie» solo aparece si no hay ninguna opción en bus.
List<TripOption> buildTripOptions(TripPlanDto plan, {int max = 5}) {
  final best = <String, TripItineraryDto>{};
  for (final itinerary in plan.itineraries) {
    final key = itinerary.signature;
    final current = best[key];
    if (current == null || itinerary.walkMeters < current.walkMeters) {
      best[key] = itinerary;
    }
  }
  final withBus = [
    for (final entry in best.entries)
      if (entry.key.isNotEmpty) entry.value,
  ];
  final chosen = withBus.isNotEmpty ? withBus : best.values.toList();
  chosen.sort((a, b) {
    final byTransfers = a.transfers.compareTo(b.transfers);
    if (byTransfers != 0) return byTransfers;
    return a.walkMeters.compareTo(b.walkMeters);
  });
  return [for (final it in chosen.take(max)) TripOption(it)];
}

/// Distancia máxima de un bus al recorrido de su tramo para aceptarlo solo
/// por código de ruta, sin empresa: un código corto podría repetirse en otra
/// zona de la ciudad. 1,5 km deja
/// pasar al bus que viene unos minutos antes de tu paradero.
const double legCorridorMeters = 1500;

/// Buses en vivo que sirven a una forma de llegar: los de las rutas de sus
/// tramos en bus. Con «Formas de llegar» abierto el mapa no muestra buses
/// que no te llevan.
///
/// Un tramo trae el código de la ruta, pero no su empresa. Un bus le sirve si
/// la ruta del [catalog] con ese código lo reconoce (`matchesBus`: empresa +
/// código), o si su `routeCode` es ese código y va a menos de
/// [legCorridorMeters] del recorrido del tramo: así salen también las líneas
/// que no están en el catálogo.
class TripBusFilter {
  TripBusFilter(TripOption option, List<RouteDto> catalog)
    : _legs = [
        for (final leg in option.busLegs)
          if (normalizeRouteCode(leg.routeShortName) case final code
              when code.isNotEmpty)
            _LegBuses(code, leg.path, [
              for (final route in catalog)
                if (normalizeRouteCode(route.code) == code) route,
            ]),
      ];

  final List<_LegBuses> _legs;

  bool hasRoute(String code) {
    final wanted = normalizeRouteCode(code);
    return _legs.any((leg) => leg.code == wanted);
  }

  bool matches(BusInfoDto bus) => _legs.any((leg) => leg.matches(bus));
}

class _LegBuses {
  _LegBuses(this.code, this.path, this.routes);

  final String code;
  final List<LatLng> path;
  final List<RouteDto> routes;

  bool matches(BusInfoDto bus) {
    if (routes.any((route) => route.matchesBus(bus))) return true;
    if (normalizeRouteCode(bus.routeCode) != code) return false;
    return distanceToPathMeters(LatLng(bus.latitude, bus.longitude), path) <=
        legCorridorMeters;
  }
}
