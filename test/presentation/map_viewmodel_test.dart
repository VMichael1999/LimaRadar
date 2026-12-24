import 'package:fake_async/fake_async.dart';
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:limaradar/domain/dto/bus_info_dto.dart';
import 'package:limaradar/domain/dto/trip_plan_dto.dart';
import 'package:limaradar/domain/dto/place_suggestion_dto.dart';
import 'package:limaradar/domain/errors/app_failure.dart';
import 'package:limaradar/domain/repositories/bus_repository.dart';
import 'package:limaradar/domain/repositories/place_search_repository.dart';
import 'package:limaradar/domain/usecase/disconnect_bus_stream_usecase.dart';
import 'package:limaradar/domain/usecase/reverse_geocode_usecase.dart';
import 'package:limaradar/domain/usecase/search_places_usecase.dart';
import 'package:limaradar/domain/usecase/stream_buses_usecase.dart';
import 'package:limaradar/domain/usecase/update_bus_stream_query_usecase.dart';
import 'package:limaradar/domain/rules/trip_options.dart';
import 'package:limaradar/infrastructure/services/bus_interpolation_service.dart';
import 'package:limaradar/presentation/views/home/search/place_search_viewmodel.dart';
import 'package:limaradar/presentation/views/home/map/map_state.dart';
import 'package:limaradar/presentation/views/home/map/map_viewmodel.dart';

class FakeBusRepository implements BusRepository {
  final controller = StreamController<List<BusInfoDto>>.broadcast();
  final starts = <(double, double, int, int?)>[];
  final updates = <(double, double)>[];
  int disconnects = 0;
  bool failStart = false;

  @override
  Stream<List<BusInfoDto>> get buses => controller.stream;

  @override
  Future<void> startStream({
    required double latitude,
    required double longitude,
    required int radiusMeters,
    int? companyId,
  }) async {
    starts.add((latitude, longitude, radiusMeters, companyId));
    if (failStart) throw Exception('caído');
  }

  @override
  void updateQuery({
    required double latitude,
    required double longitude,
    required int radiusMeters,
    int? companyId,
  }) => updates.add((latitude, longitude));

  @override
  Future<void> disconnect() async => disconnects++;
}

class FakeLocation implements LocationProvider {
  FakeLocation({this.blocked});
  final MapStatus? blocked;

  int requests = 0;
  int checks = 0;

  @override
  Future<MapStatus?> ensurePermission({bool request = true}) async {
    request ? requests++ : checks++;
    return blocked;
  }

  @override
  Future<LatLng> currentPosition() async => const LatLng(-12.0, -77.0);
}

BusInfoDto bus(String plate, double lat, {String route = 'R'}) => BusInfoDto(
  latitude: lat,
  longitude: -77.0,
  plate: plate,
  speed: 10,
  fleetNumber: 1,
  companyId: 1,
  routeCode: route,
  side: 'A',
);

MapViewModel buildVm(FakeBusRepository repo, {MapStatus? blocked}) =>
    MapViewModel(
      streamBuses: StreamBusesUseCase(repo),
      updateBusStreamQuery: UpdateBusStreamQueryUseCase(repo),
      disconnectBusStream: DisconnectBusStreamUseCase(repo),
      interpolation: BusInterpolationService(),
      location: FakeLocation(blocked: blocked),
    );

class FakePlaceRepo implements PlaceSearchRepository {
  final queries = <String>[];
  @override
  Future<List<PlaceSuggestionDto>> search(String query) async {
    queries.add(query);
    return const [];
  }

  @override
  Future<PlaceSuggestionDto?> reverse(double latitude, double longitude) =>
      throw const UnavailableFailure();
}

void main() {
  group('MapViewModel', () {
    test('init solo resuelve el GPS: no abre el stream', () async {
      final repo = FakeBusRepository();
      final vm = buildVm(repo);
      await vm.init();
      expect(vm.state.status, MapStatus.display);
      expect(vm.state.userLocation, const LatLng(-12.0, -77.0));
      expect(vm.state.streamStatus, BusStreamStatus.idle);
      expect(repo.starts, isEmpty);
      vm.dispose();
    });

    test(
      'sin permiso queda en permissionDenied y se puede seguir sin GPS',
      () async {
        final repo = FakeBusRepository();
        final location = FakeLocation(blocked: MapStatus.permissionDenied);
        final vm = MapViewModel(
          streamBuses: StreamBusesUseCase(repo),
          updateBusStreamQuery: UpdateBusStreamQueryUseCase(repo),
          disconnectBusStream: DisconnectBusStreamUseCase(repo),
          interpolation: BusInterpolationService(),
          location: location,
        );
        await vm.init();
        expect(vm.state.status, MapStatus.permissionDenied);
        // Volver a primer plano solo comprueba: no reabre el diálogo.
        await vm.recheckPermission();
        expect(vm.state.status, MapStatus.permissionDenied);
        expect(location.requests, 1);
        expect(location.checks, 1);
        vm.continueWithoutLocation();
        expect(vm.state.status, MapStatus.display);
        expect(vm.state.cameraCenter, limaCenter);
        vm.dispose();
      },
    );

    test(
      'showBuses suscribe con radio 3000 y todas las empresas; ordena y corta en 12',
      () async {
        final repo = FakeBusRepository();
        final vm = buildVm(repo);
        await vm.init();
        await vm.showBuses();
        expect(repo.starts.single, (-12.0, -77.0, 3000, null));
        expect(vm.state.streamStatus, BusStreamStatus.loading);

        repo.controller.add([
          for (var i = 15; i > 0; i--) bus('P$i', -12.0 - i * 0.001),
        ]);
        await Future<void>.delayed(Duration.zero);
        expect(vm.state.streamStatus, BusStreamStatus.active);
        expect(vm.state.buses, hasLength(12));
        expect(vm.state.buses.first.plate, 'P1');
        vm.dispose();
      },
    );

    test('hideBuses desconecta y limpia buses y selección', () async {
      final repo = FakeBusRepository();
      final vm = buildVm(repo);
      await vm.init();
      await vm.showBuses();
      repo.controller.add([bus('A', -12.001)]);
      await Future<void>.delayed(Duration.zero);
      vm.selectBus('A');
      await vm.hideBuses();
      expect(vm.state.busesVisible, isFalse);
      expect(vm.state.buses, isEmpty);
      expect(vm.state.selectedPlate, isNull);
      expect(repo.disconnects, 1);
      // Una lista tardía no revive los buses.
      repo.controller.add([bus('B', -12.001)]);
      await Future<void>.delayed(Duration.zero);
      expect(vm.state.buses, isEmpty);
      vm.dispose();
    });

    test('error al conectar deja streamStatus.error', () async {
      final repo = FakeBusRepository()..failStart = true;
      final vm = buildVm(repo);
      await vm.init();
      await vm.showBuses();
      expect(vm.state.streamStatus, BusStreamStatus.error);
      vm.dispose();
    });

    test('alejar la cámara > 800 m ofrece «Buscar en esta zona»', () async {
      final repo = FakeBusRepository();
      final vm = buildVm(repo);
      await vm.init();
      await vm.showBuses();
      vm.onCameraMove(const LatLng(-12.01, -77.0)); // ~1,1 km
      vm.onCameraIdle();
      expect(vm.state.showSearchHere, isTrue);
      expect(vm.state.farFromUser, isTrue);
      vm.searchHere();
      expect(repo.updates.single, (-12.01, -77.0));
      expect(vm.state.showSearchHere, isFalse);
      vm.dispose();
    });

    test('los frames se congelan mientras hay un dedo en el mapa', () async {
      final repo = FakeBusRepository();
      final interpolation = BusInterpolationService();
      final vm = MapViewModel(
        streamBuses: StreamBusesUseCase(repo),
        updateBusStreamQuery: UpdateBusStreamQueryUseCase(repo),
        disconnectBusStream: DisconnectBusStreamUseCase(repo),
        interpolation: interpolation,
        location: FakeLocation(),
      );
      await vm.init();
      vm.setMapTouching(true);
      final frame = {
        'bus_A': const InterpolatedBus(
          position: LatLng(-12, -77),
          rotation: 0,
          alpha: 1,
        ),
      };
      interpolation.onMarkersReady(frame);
      expect(vm.state.interpolated, isEmpty);
      vm.setMapTouching(false);
      expect(vm.state.interpolated, frame);
      vm.dispose();
    });

    group('con «Formas de llegar»', () {
      // Tramo en bus de la D90 (fuera del catálogo) sobre la longitud -77.
      const leg = TripLegDto(
        mode: TripLegMode.bus,
        from: TripPlaceDto(name: 'El Molino', position: LatLng(-12.0, -77.0)),
        to: TripPlaceDto(name: 'La Fuente', position: LatLng(-12.05, -77.0)),
        routeShortName: 'D90',
      );
      final trip = TripBusFilter(
        TripOption(const TripItineraryDto([leg])),
        const [],
      );

      test(
        'filtra por el viaje ANTES de recortar a los 12 más cercanos',
        () async {
          final repo = FakeBusRepository();
          final vm = buildVm(repo);
          await vm.init();
          await vm.showBuses();
          vm.setTripFilter(trip);
          repo.controller.add([
            // 20 buses de otras líneas más cerca que los de la D90.
            for (var i = 1; i <= 20; i++) bus('R$i', -12.0 - i * 0.0001),
            for (var i = 1; i <= 3; i++)
              bus('L$i', -12.01 - i * 0.001, route: 'D90'),
          ]);
          await Future<void>.delayed(Duration.zero);
          expect(vm.state.buses.map((b) => b.plate), ['L1', 'L2', 'L3']);
          // Al cerrar el viaje vuelven todos, recortados a 12.
          vm.setTripFilter(null);
          expect(vm.state.buses, hasLength(12));
          vm.dispose();
        },
      );

      test('seguir una línea fuera del catálogo abre el stream donde se sube '
          'y avisa si no llega ningún bus', () {
        fakeAsync((async) {
          final repo = FakeBusRepository();
          final vm = buildVm(repo);
          vm.init();
          async.flushMicrotasks();
          vm.setTripFilter(trip);
          vm.followTripLeg(leg);
          async.flushMicrotasks();
          expect(repo.starts.single, (-12.0, -77.0, 3000, null));
          expect(vm.state.followedRoute, 'D90');
          expect(vm.state.followedRouteTimedOut, isFalse);

          repo.controller.add([bus('R1', -12.0001)]);
          async.elapse(const Duration(seconds: 10));
          expect(vm.state.followedRouteBusCount, 0);
          expect(vm.state.followedRouteTimedOut, isTrue);

          // Si aparece después, el aviso se va solo (hay buses de la línea).
          repo.controller.add([bus('L1', -12.02, route: 'D90')]);
          async.flushMicrotasks();
          expect(vm.state.followedRouteBusCount, 1);

          // Otra opción sin esa línea deja de seguirla.
          vm.setTripFilter(null);
          expect(vm.state.followedRoute, isNull);
          vm.dispose();
        });
      });

      test('los buses del viaje abren el stream donde se sube', () async {
        final repo = FakeBusRepository();
        final vm = buildVm(repo);
        await vm.init();
        await vm.showTripBuses(const LatLng(-12.0, -77.0));
        expect(repo.starts.single, (-12.0, -77.0, 3000, null));
        expect(vm.state.lastQueryCenter, const LatLng(-12.0, -77.0));
        vm.dispose();
      });

      test('«Actualizar» vuelve a pedir los buses y muestra la búsqueda '
          'hasta la próxima lista', () async {
        final repo = FakeBusRepository();
        final vm = buildVm(repo);
        await vm.init();
        await vm.showBuses(const LatLng(-12.1, -77.1));
        repo.controller.add([bus('R1', -12.1)]);
        await Future<void>.delayed(Duration.zero);
        expect(vm.state.streamStatus, BusStreamStatus.active);

        await vm.showTripBuses(const LatLng(-12.0, -77.0));
        expect(repo.starts, hasLength(1));
        expect(repo.updates.single, (-12.0, -77.0));
        expect(vm.state.streamStatus, BusStreamStatus.loading);

        repo.controller.add([bus('R1', -12.0)]);
        await Future<void>.delayed(Duration.zero);
        expect(vm.state.streamStatus, BusStreamStatus.active);
        vm.dispose();
      });

      test('si el stream falló, «Ver buses» reconecta', () async {
        final repo = FakeBusRepository()..failStart = true;
        final vm = buildVm(repo);
        await vm.init();
        await vm.showBuses();
        expect(vm.state.streamStatus, BusStreamStatus.error);
        repo.failStart = false;
        await vm.showTripBuses(const LatLng(-12.0, -77.0));
        expect(repo.starts, hasLength(2));
        expect(repo.updates, isEmpty);
        vm.dispose();
      });

      test('si ya hay stream, solo re-centra la consulta', () async {
        final repo = FakeBusRepository();
        final vm = buildVm(repo);
        await vm.init();
        await vm.showBuses(const LatLng(-12.1, -77.1));
        await vm.followTripLeg(leg);
        expect(repo.starts, hasLength(1));
        expect(repo.updates.single, (-12.0, -77.0));
        expect(vm.state.lastQueryCenter, const LatLng(-12.0, -77.0));
        await vm.hideBuses();
        expect(vm.state.followedRoute, isNull);
        vm.dispose();
      });
    });
  });

  group('PlaceSearchViewModel', () {
    test('menos de 3 letras no busca; con debounce busca una vez', () {
      fakeAsync((async) {
        final repo = FakePlaceRepo();
        final vm = PlaceSearchViewModel(
          searchPlaces: SearchPlacesUseCase(repo),
          debounce: const Duration(milliseconds: 500),
        );
        vm.onQueryChanged('pl');
        async.elapse(const Duration(seconds: 1));
        expect(repo.queries, isEmpty);
        expect(vm.state.tooShort, isTrue);

        vm.onQueryChanged('pla');
        async.elapse(const Duration(milliseconds: 200));
        vm.onQueryChanged('plaza ');
        expect(vm.state.loading, isTrue);
        async.elapse(const Duration(milliseconds: 600));
        expect(repo.queries, ['plaza']);
        expect(vm.state.searched, isTrue);
        expect(vm.state.loading, isFalse);
        vm.dispose();
      });
    });

    test('PlaceAddressViewModel muestra coordenadas si no hay dirección', () {
      fakeAsync((async) {
        final vm = PlaceAddressViewModel(
          reverseGeocode: ReverseGeocodeUseCase(FakePlaceRepo()),
          debounce: const Duration(milliseconds: 100),
        );
        vm.onPinMoved(const LatLng(-12.1, -77.03));
        expect(vm.state.loading, isTrue);
        async.elapse(const Duration(milliseconds: 150));
        expect(vm.state.unavailable, isTrue);
        expect(vm.state.displayLabel, '-12.10000, -77.03000');
        vm.dispose();
      });
    });
  });
}
