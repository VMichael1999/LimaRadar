import '../dto/place_suggestion_dto.dart';

/// Búsqueda de lugares y dirección de un punto.
abstract class PlaceSearchRepository {
  Future<List<PlaceSuggestionDto>> search(String query);

  Future<PlaceSuggestionDto?> reverse(double latitude, double longitude);
}
