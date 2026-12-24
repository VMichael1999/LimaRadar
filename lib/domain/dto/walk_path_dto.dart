import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../core/geo/geo_utils.dart';
import '../rules/trip_options.dart' show walkMinutes;

/// Camino a pie desde el usuario hasta un paradero.
class WalkPathDto {
  WalkPathDto(this.points, {this.byStreets = true});

  /// Línea recta, cuando no se pudo saber por dónde van las calles.
  WalkPathDto.straight(LatLng from, LatLng to)
    : this([from, to], byStreets: false);

  final List<LatLng> points;

  /// Sigue las calles. En línea recta la distancia real es mayor, así que no
  /// se dan minutos.
  final bool byStreets;

  late final double meters = pathLengthMeters(points);

  int? get minutes => byStreets ? walkMinutes(meters) : null;
}
