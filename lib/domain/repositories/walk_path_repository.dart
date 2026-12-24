import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../dto/walk_path_dto.dart';

/// Camino a pie entre dos puntos.
abstract class WalkPathRepository {
  /// Por las calles o, si el servicio no responde, en línea recta.
  Future<WalkPathDto> between(LatLng from, LatLng to);
}
