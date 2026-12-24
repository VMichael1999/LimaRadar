import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/geo/geo_utils.dart';
import '../../../domain/datasources/place_search_datasource.dart';
import '../../../domain/dto/place_suggestion_dto.dart';
import '../../../domain/rules/route_catalog.dart';
import 'demo_data.dart';

/// Busca en la lista fija de lugares de ejemplo.
class DemoPlaceSearchDataSource implements PlaceSearchDataSource {
  const DemoPlaceSearchDataSource({
    this.latency = const Duration(milliseconds: 300),
  });

  final Duration latency;

  /// Hasta esta distancia un punto toma el nombre del lugar.
  static const double _reverseMaxMeters = 300;

  @override
  Future<List<PlaceSuggestionDto>> search(String query) async {
    await Future<void>.delayed(latency);
    final wanted = normalizeSearchText(query);
    return [
      for (final place in demoPlaces)
        if (normalizeSearchText(place.displayName).contains(wanted)) place,
    ];
  }

  @override
  Future<PlaceSuggestionDto?> reverse(double latitude, double longitude) async {
    await Future<void>.delayed(latency);
    return nearestWithin(
      demoPlaces,
      LatLng(latitude, longitude),
      (place) => LatLng(place.latitude, place.longitude),
      _reverseMaxMeters,
    )?.item;
  }
}
