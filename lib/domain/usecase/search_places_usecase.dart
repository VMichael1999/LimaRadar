import '../dto/place_suggestion_dto.dart';
import '../repositories/place_search_repository.dart';

class SearchPlacesUseCase {
  const SearchPlacesUseCase(this._repository);

  final PlaceSearchRepository _repository;

  Future<List<PlaceSuggestionDto>> call(String query) =>
      _repository.search(query.trim());
}
