import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../core/geo/geo_utils.dart' as geo;

/// Formas de llegar de un punto a otro.
class TripPlanDto {
  const TripPlanDto(this.itineraries);

  final List<TripItineraryDto> itineraries;
}

class TripItineraryDto {
  const TripItineraryDto(this.legs);

  final List<TripLegDto> legs;

  List<TripLegDto> get busLegs => [
    for (final leg in legs)
      if (leg.isBus) leg,
  ];

  /// Cambios de bus: 0 = directo.
  int get transfers => busLegs.isEmpty ? 0 : busLegs.length - 1;

  double get walkMeters => _sum(legs.where((l) => l.isWalk));
  double get busMeters => _sum(legs.where((l) => l.isBus));

  static double _sum(Iterable<TripLegDto> legs) =>
      legs.fold(0, (total, leg) => total + leg.distanceMeters);

  /// Secuencia de buses («D10», «D10>D20»): dos itinerarios con la misma son
  /// la misma forma de llegar con otra caminata.
  String get signature => busLegs.map((l) => l.routeCode).join('>');
}

enum TripLegMode { walk, bus }

class TripLegDto {
  const TripLegDto({
    required this.mode,
    required this.from,
    required this.to,
    this.points = const [],
    this.routeShortName,
    this.routeName,
    this.agencyName,
  });

  final TripLegMode mode;
  final TripPlaceDto from;
  final TripPlaceDto to;
  final List<LatLng> points;

  /// Código corto del bus.
  final String? routeShortName;

  /// Origen y destino de la ruta.
  final String? routeName;
  final String? agencyName;

  bool get isWalk => mode == TripLegMode.walk;
  bool get isBus => mode == TripLegMode.bus;

  String get routeCode => (routeShortName ?? routeName ?? '?').trim();

  /// Largo del trazado.
  double get distanceMeters => geo.pathLengthMeters(path);

  /// Puntos a dibujar: el trazado o, si no vino, la recta.
  List<LatLng> get path =>
      points.length >= 2 ? points : [from.position, to.position];
}

class TripPlaceDto {
  const TripPlaceDto({required this.name, required this.position});

  final String name;
  final LatLng position;
}
