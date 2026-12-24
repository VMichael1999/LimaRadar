import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../config/app_config.dart';
import 'geo_utils.dart';

/// «Buscar en esta zona»: el centro se alejó de la última consulta.
bool shouldOfferSearchHere({
  required LatLng? lastQueryCenter,
  required LatLng cameraCenter,
}) {
  if (lastQueryCenter == null) return false;
  return distanceMeters(lastQueryCenter, cameraCenter) >
      AppConfig.searchHereDistanceMeters;
}

/// «Estás lejos»: el usuario está lejos del centro del mapa.
bool isFarFromUser({required LatLng? user, required LatLng cameraCenter}) {
  if (user == null) return false;
  return distanceMeters(user, cameraCenter) > AppConfig.farFromUserMeters;
}

/// Ordena por distancia a [origin] y se queda con los [max] más cercanos.
List<T> nearestFirst<T>(
  Iterable<T> items,
  LatLng origin,
  LatLng Function(T item) position, {
  required int max,
}) {
  final withDistance = [
    for (final item in items) (item, distanceMeters(origin, position(item))),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return withDistance.take(max).map((e) => e.$1).toList();
}
