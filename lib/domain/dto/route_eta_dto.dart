import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Próximo bus de una ruta en un paradero.
class RouteEtaDto {
  const RouteEtaDto({
    required this.minutes,
    this.stopName,
    this.position,
    this.side,
    this.plate,
  });

  final double minutes;
  final String? stopName;
  final LatLng? position;
  final String? side;
  final String? plate;
}
