import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Paradero de una ruta.
class StopDto {
  const StopDto({
    this.id,
    required this.name,
    this.position,
    this.side,
    this.order,
    this.scheduledTime,
  });

  final int? id;
  final String name;
  final LatLng? position;

  /// `A` (ida) o `B` (vuelta).
  final String? side;
  final int? order;

  /// Hora programada, `HH:mm`.
  final String? scheduledTime;
}
