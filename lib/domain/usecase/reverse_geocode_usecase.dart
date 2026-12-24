import '../dto/place_suggestion_dto.dart';
import '../repositories/place_search_repository.dart';

class ReverseGeocodeUseCase {
  const ReverseGeocodeUseCase(this._repository);

  final PlaceSearchRepository _repository;

  Future<PlaceSuggestionDto?> call(double latitude, double longitude) =>
      _repository.reverse(latitude, longitude);
}
