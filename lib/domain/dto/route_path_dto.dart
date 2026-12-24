import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Trazado de un sentido de la ruta.
class RoutePathDto {
  const RoutePathDto({required this.id, this.side, this.points = const []});

  final int id;

  /// `A` (ida) o `B` (vuelta).
  final String? side;
  final List<LatLng> points;
}
