import '../../domain/datasources/place_search_datasource.dart';
import '../../domain/dto/place_suggestion_dto.dart';
import '../../domain/repositories/place_search_repository.dart';

class PlaceSearchRepositoryImpl implements PlaceSearchRepository {
  PlaceSearchRepositoryImpl(this._dataSource);

  final PlaceSearchDataSource _dataSource;

  @override
  Future<List<PlaceSuggestionDto>> search(String query) =>
      _dataSource.search(query);

  @override
  Future<PlaceSuggestionDto?> reverse(double latitude, double longitude) =>
      _dataSource.reverse(latitude, longitude);
}
