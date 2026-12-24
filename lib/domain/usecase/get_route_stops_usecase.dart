import '../dto/stop_dto.dart';
import '../dto/route_dto.dart';
import '../repositories/routes_repository.dart';

class GetRouteStopsUseCase {
  const GetRouteStopsUseCase(this._repository);

  final RoutesRepository _repository;

  Future<List<StopDto>> call(RouteDto route) => _repository.getStops(route);
}
