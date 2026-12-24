import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:limaradar/core/config/app_config.dart';
import 'package:limaradar/domain/dto/bus_info_dto.dart';
import 'package:limaradar/domain/dto/route_dto.dart';
import 'package:limaradar/domain/repositories/bus_repository.dart';
import 'package:limaradar/domain/repositories/routes_repository.dart';
import 'package:limaradar/domain/usecase/disconnect_bus_stream_usecase.dart';
import 'package:limaradar/domain/usecase/stream_buses_usecase.dart';
import 'package:limaradar/infrastructure/utils/key_value_store.dart';
import 'package:limaradar/presentation/theme/app_theme.dart';
import 'package:limaradar/presentation/views/home/routes/companies_view.dart';
import 'package:limaradar/presentation/views/home/routes/company_live_routes_controller.dart';
import 'package:limaradar/presentation/views/home/routes/favorite_routes_controller.dart';
import 'package:limaradar/presentation/views/home/home_providers.dart';

RouteDto _route(int code, String name) => RouteDto(
  companyId: 5,
  companyName: 'Expreso Vicuña',
  id: code,
  name: name,
  code: name,
);

BusInfoDto _bus(String route) => BusInfoDto(
  latitude: -12,
  longitude: -77,
  plate: 'TST001',
  speed: 10,
  fleetNumber: 1,
  companyId: 5,
  routeCode: route,
  side: 'A',
);

/// Canal que manda [frame] al conectar; sin él, se queda callado.
class _BusRepository implements BusRepository {
  final _frames = StreamController<List<BusInfoDto>>.broadcast();
  final starts = <(int, int?)>[];
  int disconnects = 0;
  bool down = false;
  List<BusInfoDto>? frame;

  @override
  Stream<List<BusInfoDto>> get buses => _frames.stream;

  @override
  Future<void> startStream({
    required double latitude,
    required double longitude,
    required int radiusMeters,
    int? companyId,
  }) async {
    starts.add((radiusMeters, companyId));
    if (down) throw Exception('caído');
    if (frame case final frame?) scheduleMicrotask(() => _frames.add(frame));
  }

  @override
  Future<void> disconnect() async => disconnects++;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

CompanyLiveRoutesController _company(_BusRepository repository) =>
    CompanyLiveRoutesController(
      streamBuses: StreamBusesUseCase(repository),
      disconnectBusStream: DisconnectBusStreamUseCase(repository),
      timeout: const Duration(milliseconds: 50),
    );

class _RoutesRepository implements RoutesRepository {
  @override
  Future<List<RouteDto>> getRoutes() async => [
    for (final (i, name) in ['A1', 'B2', 'C3', 'D4'].indexed) _route(i, name),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  group('Rutas en vivo', () {
    final routes = [_route(1, 'A1'), _route(2, 'B2')];

    test('una consulta de toda la ciudad dice qué rutas transmiten', () async {
      final repository = _BusRepository()..frame = [_bus('B2'), _bus('Z9')];
      final controller = _company(repository);
      await controller.check(routes);
      expect(controller.state.liveIds, {'5:2'});
      expect(controller.state.checked, isTrue);
      expect(repository.starts, [(AppConfig.cityRadiusMeters, null)]);
      expect(repository.disconnects, 1);
    });

    test('caído o callado: avisa y cierra el canal', () async {
      for (final down in [true, false]) {
        final repository = _BusRepository()..down = down;
        final controller = _company(repository);
        await controller.check(routes);
        expect(controller.state.failed, isTrue);
        expect(controller.state.checking, isFalse);
        expect(repository.disconnects, 1);
      }
    });

    testWidgets('favoritas primero, luego en vivo y el resto', (tester) async {
      tester.view
        ..physicalSize = const Size(390, 1200)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final buses = _BusRepository()..frame = [_bus('B2'), _bus('D4')];
      // Favoritas: A1 (sin buses) y D4 (en vivo).
      final store = InMemoryStore();
      store.lists[FavoriteRoutesController.storageKey] = ['5:0', '5:3'];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            routesRepositoryProvider.overrideWithValue(_RoutesRepository()),
            companyLiveRoutesProvider.overrideWith((_) => _company(buses)),
            favoriteRoutesProvider.overrideWith(
              (_) => FavoriteRoutesController(store),
            ),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const CompaniesView(),
          ),
        ),
      );
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final order = [
        for (final text in [
          'TUS FAVORITAS · 2',
          'D4',
          'A1',
          'CON BUSES EN VIVO · 1',
          'B2',
          'SIN BUSES EN VIVO · 1',
          'C3',
        ])
          tester.getTopLeft(find.text(text)).dy,
      ];
      expect(order, [...order]..sort());
      expect(find.text('En vivo'), findsNWidgets(2));
      expect(buses.starts, hasLength(1));
      expect(tester.takeException(), isNull);
    });
  });
}
