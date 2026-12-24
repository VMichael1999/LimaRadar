import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../domain/datasources/bus_datasource.dart';
import '../../../domain/datasources/place_search_datasource.dart';
import '../../../domain/datasources/transit_datasource.dart';
import '../../../domain/dto/route_dto.dart';
import '../../../domain/repositories/bus_repository.dart';
import '../../../domain/repositories/place_search_repository.dart';
import '../../../domain/repositories/routes_repository.dart';
import '../../../domain/repositories/trip_plan_repository.dart';
import '../../../domain/usecase/disconnect_bus_stream_usecase.dart';
import '../../../domain/usecase/get_routes_usecase.dart';
import '../../../domain/usecase/get_route_paths_usecase.dart';
import '../../../domain/usecase/get_route_eta_usecase.dart';
import '../../../domain/usecase/get_route_stops_usecase.dart';
import '../../../domain/usecase/plan_trip_usecase.dart';
import '../../../domain/usecase/reverse_geocode_usecase.dart';
import '../../../domain/usecase/search_places_usecase.dart';
import '../../../domain/usecase/stream_buses_usecase.dart';
import '../../../domain/usecase/update_bus_stream_query_usecase.dart';
import '../../../infrastructure/data/demo/demo_bus_datasource.dart';
import '../../../infrastructure/data/demo/demo_place_search_datasource.dart';
import '../../../infrastructure/data/demo/demo_transit_datasource.dart';
import '../../../infrastructure/repositories/bus_repository_impl.dart';
import '../../../infrastructure/repositories/place_search_repository_impl.dart';
import '../../../infrastructure/repositories/routes_repository_impl.dart';
import '../../../infrastructure/repositories/trip_plan_repository_impl.dart';
import '../../../infrastructure/services/bus_interpolation_service.dart';
import 'search/place_search_viewmodel.dart';
import 'routes/company_live_routes_controller.dart';
import 'routes/live_routes_controller.dart';
import 'routes/route_details_viewmodel.dart';
import 'routes/routes_search_viewmodel.dart';
import 'map/demo_location_provider.dart';
import 'map/map_state.dart';
import 'map/map_viewmodel.dart';
import 'trip/trip_plan_viewmodel.dart';

// ── Buses (mapa general) ─────────────────────────────────────────────

/// Fuente de los buses en vivo. Se llama una vez por canal: el mapa, la lista
/// de rutas y el detalle tienen suscripciones distintas.
///
/// Para usar un servicio propio, devuelve aquí tu [BusDataSource] y cambia
/// también [transitDataSourceProvider] y [placeSearchDataSourceProvider].
BusDataSource createBusDataSource() => DemoBusDataSource();

final busRepositoryProvider = Provider<BusRepository>(
  (_) => BusRepositoryImpl(createBusDataSource()),
);

final busInterpolationServiceProvider = Provider<BusInterpolationService>((
  ref,
) {
  final service = BusInterpolationService();
  ref.onDispose(service.stop);
  return service;
});

final mapViewModelProvider = StateNotifierProvider<MapViewModel, MapState>((
  ref,
) {
  final repository = ref.watch(busRepositoryProvider);
  return MapViewModel(
    streamBuses: StreamBusesUseCase(repository),
    updateBusStreamQuery: UpdateBusStreamQueryUseCase(repository),
    disconnectBusStream: DisconnectBusStreamUseCase(repository),
    interpolation: ref.watch(busInterpolationServiceProvider),
    location: const DemoLocationProvider(),
  );
});

// ── Rutas y paraderos ─────────────────────────────────────────────────────────

final transitDataSourceProvider = Provider<TransitDataSource>(
  (_) => DemoTransitDataSource(),
);

final routesRepositoryProvider = Provider<RoutesRepository>(
  (ref) => RoutesRepositoryImpl(ref.watch(transitDataSourceProvider)),
);

// ── Formas de llegar ───────────────────────────────────────────

final tripPlanRepositoryProvider = Provider<TripPlanRepository>(
  (ref) => TripPlanRepositoryImpl(ref.watch(transitDataSourceProvider)),
);

final tripPlanViewModelProvider =
    StateNotifierProvider<TripPlanViewModel, TripPlanState>((ref) {
      final repository = ref.watch(tripPlanRepositoryProvider);
      return TripPlanViewModel(
        planTrip: PlanTripUseCase(repository),
        getLegEta: GetLegEtaUseCase(repository),
      );
    });

// ── Búsqueda de lugares ──────────────────────────────────────────────

final placeSearchDataSourceProvider = Provider<PlaceSearchDataSource>(
  (_) => const DemoPlaceSearchDataSource(),
);

final placeSearchRepositoryProvider = Provider<PlaceSearchRepository>(
  (ref) => PlaceSearchRepositoryImpl(ref.watch(placeSearchDataSourceProvider)),
);

final placeSearchViewModelProvider =
    StateNotifierProvider.autoDispose<PlaceSearchViewModel, PlaceSearchState>((
      ref,
    ) {
      final repository = ref.watch(placeSearchRepositoryProvider);
      return PlaceSearchViewModel(
        searchPlaces: SearchPlacesUseCase(repository),
      );
    });

final placeAddressViewModelProvider =
    StateNotifierProvider<PlaceAddressViewModel, PlaceAddressState>((ref) {
      return PlaceAddressViewModel(
        reverseGeocode: ReverseGeocodeUseCase(
          ref.watch(placeSearchRepositoryProvider),
        ),
      );
    });

// ── Empresas → rutas ─────────────────────────────────────────────────

final routesSearchViewModelProvider =
    StateNotifierProvider<RoutesSearchViewModel, RoutesSearchState>((ref) {
      return RoutesSearchViewModel(
        getRoutes: GetRoutesUseCase(ref.watch(routesRepositoryProvider)),
      );
    });

final companyLiveRoutesProvider =
    StateNotifierProvider<CompanyLiveRoutesController, LiveRoutesState>((_) {
      // Canal propio: no toca la suscripción del mapa general.
      final repository = BusRepositoryImpl(createBusDataSource());
      return CompanyLiveRoutesController(
        streamBuses: StreamBusesUseCase(repository),
        disconnectBusStream: DisconnectBusStreamUseCase(repository),
      );
    });

/// Argumento del detalle: la ruta y la ubicación del usuario al abrirlo.
typedef RouteDetailsArgs = ({RouteDto route, LatLng? userLocation});

final routeDetailsViewModelProvider = StateNotifierProvider.autoDispose
    .family<RouteDetailsViewModel, RouteDetailsState, RouteDetailsArgs>((
      ref,
      args,
    ) {
      // Canal propio: no comparte la suscripción del mapa general.
      final busRepository = BusRepositoryImpl(createBusDataSource());
      final routes = ref.watch(routesRepositoryProvider);
      return RouteDetailsViewModel(
        route: args.route,
        userLocation: args.userLocation,
        getPaths: GetRoutePathsUseCase(routes),
        getStops: GetRouteStopsUseCase(routes),
        getEta: GetRouteEtaUseCase(routes),
        streamBuses: StreamBusesUseCase(busRepository),
        updateBusStreamQuery: UpdateBusStreamQueryUseCase(busRepository),
        disconnectBusStream: DisconnectBusStreamUseCase(busRepository),
        interpolation: BusInterpolationService(),
      );
    });
