import '../dto/route_path_dto.dart';
import '../dto/route_dto.dart';
import '../repositories/routes_repository.dart';

class GetRoutePathsUseCase {
  const GetRoutePathsUseCase(this._repository);

  final RoutesRepository _repository;

  Future<List<RoutePathDto>> call(RouteDto route) =>
      _repository.getPaths(route);
}
