import '../dto/route_dto.dart';
import '../repositories/routes_repository.dart';

class GetRoutesUseCase {
  const GetRoutesUseCase(this._repository);

  final RoutesRepository _repository;

  Future<List<RouteDto>> call() => _repository.getRoutes();
}
