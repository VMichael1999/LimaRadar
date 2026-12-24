import 'package:flutter_riverpod/legacy.dart';

import '../../../../domain/dto/bus_info_dto.dart';
import '../../../../domain/dto/route_dto.dart';
import '../../../../domain/errors/app_failure.dart';
import '../../../../domain/rules/route_catalog.dart';
import '../../../../domain/rules/route_rules.dart';
import '../../../../domain/usecase/get_routes_usecase.dart';

enum LoadStatus { idle, loading, ready, error }

class RoutesSearchState {
  const RoutesSearchState({
    this.status = LoadStatus.idle,
    this.routes = const [],
    this.companies = const [],
    this.query = '',
    this.error,
  });

  final LoadStatus status;
  final List<RouteDto> routes;

  /// Empresas visibles (ya filtradas por [query]).
  final List<CompanyGroup> companies;
  final String query;
  final String? error;

  RoutesSearchState copyWith({
    LoadStatus? status,
    List<RouteDto>? routes,
    List<CompanyGroup>? companies,
    String? query,
    String? error,
    bool clearError = false,
  }) {
    return RoutesSearchState(
      status: status ?? this.status,
      routes: routes ?? this.routes,
      companies: companies ?? this.companies,
      query: query ?? this.query,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Catálogo de empresas → rutas con filtro local.
class RoutesSearchViewModel extends StateNotifier<RoutesSearchState> {
  RoutesSearchViewModel({required GetRoutesUseCase getRoutes})
    : _getRoutes = getRoutes,
      super(const RoutesSearchState());

  final GetRoutesUseCase _getRoutes;
  List<CompanyGroup> _allCompanies = const [];

  Future<void> load({bool force = false}) async {
    if (!force &&
        (state.status == LoadStatus.loading ||
            state.status == LoadStatus.ready)) {
      return;
    }
    state = state.copyWith(status: LoadStatus.loading, clearError: true);
    try {
      final routes = await _getRoutes();
      if (!mounted) return;
      _allCompanies = groupRoutesByCompany(routes);
      state = state.copyWith(
        status: LoadStatus.ready,
        routes: routes,
        companies: filterCompanies(_allCompanies, state.query),
      );
    } on AppFailure catch (failure) {
      if (!mounted) return;
      state = state.copyWith(
        status: LoadStatus.error,
        error: switch (failure) {
          NetworkFailure() => 'Sin conexión. Revisa tu internet.',
          _ => 'No pudimos cargar las rutas.',
        },
      );
    }
  }

  void onQueryChanged(String query) {
    state = state.copyWith(
      query: query,
      companies: filterCompanies(_allCompanies, query),
    );
  }

  /// Ruta del catálogo que corresponde a un bus del mapa.
  RouteDto? routeForBus(BusInfoDto bus) {
    for (final route in state.routes) {
      if (route.matchesBus(bus)) return route;
    }
    return null;
  }
}
