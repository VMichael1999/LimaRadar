import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../domain/dto/walk_path_dto.dart';
import '../../domain/repositories/walk_path_repository.dart';

/// Camino a pie en línea recta: la demo no consulta ningún servicio de calles.
class StraightWalkPathRepository implements WalkPathRepository {
  const StraightWalkPathRepository();

  @override
  Future<WalkPathDto> between(LatLng from, LatLng to) async =>
      WalkPathDto.straight(from, to);
}
