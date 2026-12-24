import '../dto/place_suggestion_dto.dart';

/// Búsqueda de lugares y dirección de un punto. Lanza `AppFailure`.
abstract class PlaceSearchDataSource {
  Future<List<PlaceSuggestionDto>> search(String query);

  /// `null` si no hay nada conocido cerca.
  Future<PlaceSuggestionDto?> reverse(double latitude, double longitude);
}
