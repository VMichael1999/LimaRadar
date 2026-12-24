import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:limaradar/domain/dto/stop_dto.dart';
import 'package:limaradar/domain/dto/route_path_dto.dart';
import 'package:limaradar/domain/dto/route_dto.dart';
import 'package:limaradar/domain/dto/route_eta_dto.dart';
import 'package:limaradar/domain/errors/app_failure.dart';
import 'package:limaradar/domain/repositories/routes_repository.dart';
import 'package:limaradar/domain/usecase/get_routes_usecase.dart';
import 'package:limaradar/presentation/views/home/routes/routes_search_viewmodel.dart';

class FakeRoutes implements RoutesRepository {
  Object? error;

  @override
  Future<List<RouteDto>> getRoutes() async {
    final e = error;
    if (e != null) throw e;
    return const [
      RouteDto(
        companyId: 1,
        companyName: 'Transportes Colibrí',
        id: 1,
        name: 'D10',
      ),
      RouteDto(companyId: 2, companyName: 'Línea Lúcuma', id: 2, name: 'D30'),
    ];
  }

  @override
  Future<List<RoutePathDto>> getPaths(RouteDto route) async => const [];
  @override
  Future<List<StopDto>> getStops(RouteDto route) async => const [];
  @override
  Future<RouteEtaDto?> getRouteEta(
    RouteDto route, {
    required LatLng from,
    required LatLng to,
  }) async => null;
}

void main() {
  test('sin conexión lo dice y permite reintentar', () async {
    final repo = FakeRoutes()..error = const NetworkFailure();
    final vm = RoutesSearchViewModel(getRoutes: GetRoutesUseCase(repo));
    await vm.load();
    expect(vm.state.status, LoadStatus.error);
    expect(vm.state.error, contains('Sin conexión'));

    repo.error = null;
    await vm.load(force: true);
    expect(vm.state.status, LoadStatus.ready);
    expect(vm.state.companies, hasLength(2));
    vm.onQueryChanged('colibri');
    expect(vm.state.companies.single.companyId, 1);
    vm.dispose();
  });

  test('otro error queda en error', () async {
    final repo = FakeRoutes()..error = const BackendFailure('caído');
    final vm = RoutesSearchViewModel(getRoutes: GetRoutesUseCase(repo));
    await vm.load();
    expect(vm.state.status, LoadStatus.error);
    vm.dispose();
  });
}
