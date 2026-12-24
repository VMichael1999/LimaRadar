import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/geo/geo_utils.dart';
import '../../../../domain/dto/walk_path_dto.dart';
import '../../../../domain/repositories/walk_path_repository.dart';
import '../../../../infrastructure/repositories/straight_walk_path_repository.dart';

final walkPathRepositoryProvider = Provider<WalkPathRepository>(
  (_) => const StraightWalkPathRepository(),
);

final _walkPathProvider = FutureProvider.autoDispose
    .family<WalkPathDto, ({LatLng from, LatLng to})>(
      (ref, ends) =>
          ref.watch(walkPathRepositoryProvider).between(ends.from, ends.to),
    );

/// Camino a pie de [user] a su paradero más cercano; `null` mientras llega o
/// si está demasiado lejos para ir andando. Se llama desde `build`.
WalkPathDto? watchWalkPath(WidgetRef ref, LatLng? user, LatLng? stop) {
  if (user == null || stop == null) return null;
  if (distanceMeters(user, stop) > AppConfig.maxWalkToStopMeters) return null;
  return ref.watch(_walkPathProvider((from: user, to: stop))).value;
}
