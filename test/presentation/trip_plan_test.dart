import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:limaradar/presentation/widgets/skeleton.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:limaradar/domain/dto/trip_plan_dto.dart';
import 'package:limaradar/domain/dto/route_eta_dto.dart';
import 'package:limaradar/domain/errors/app_failure.dart';
import 'package:limaradar/domain/repositories/trip_plan_repository.dart';
import 'package:limaradar/domain/usecase/plan_trip_usecase.dart';
import 'package:limaradar/presentation/views/home/map/map_state.dart';
import 'package:limaradar/presentation/views/home/trip/trip_plan_sheet.dart';
import 'package:limaradar/presentation/views/home/trip/trip_plan_viewmodel.dart';

import '../fixtures/trip_fixtures.dart';

class FakeTripRepo implements TripPlanRepository {
  Object? planError;
  Completer<TripPlanDto>? gate;
  final etaCalls = <String?>[];
  RouteEtaDto? eta = const RouteEtaDto(minutes: 6.4, plate: 'DMO-101');

  @override
  Future<TripPlanDto> plan({required LatLng from, required LatLng to}) async {
    if (planError case final error?) throw error;
    if (gate case final g?) return g.future;
    return samplePlan;
  }

  @override
  Future<RouteEtaDto?> legEta(TripLegDto leg) async {
    etaCalls.add(leg.routeShortName);
    return eta;
  }
}

const _from = LatLng(-12.0464, -77.0428);
const _to = LatLng(-12.08985, -77.04998);

TripPlanViewModel _vm(FakeTripRepo repo) => TripPlanViewModel(
  planTrip: PlanTripUseCase(repo),
  getLegEta: GetLegEtaUseCase(repo),
);

void main() {
  group('TripPlanViewModel', () {
    test('plan → listo, opción 1 elegida y ETA de su primer bus', () async {
      final repo = FakeTripRepo();
      final vm = _vm(repo);
      final future = vm.plan(from: _from, to: _to, toLabel: 'Destino');
      expect(vm.state.status, TripPlanStatus.loading);
      expect(vm.state.isOpen, isTrue);
      await future;
      await pumpEventQueue();
      expect(vm.state.status, TripPlanStatus.ready);
      expect(vm.state.options, hasLength(2));
      expect(vm.state.selected, 0);
      expect(repo.etaCalls, ['D10']);
      expect(vm.state.etas[0]?.minutes, 6.4);
    });

    test('select carga la ETA una sola vez por opción', () async {
      final repo = FakeTripRepo();
      final vm = _vm(repo);
      await vm.plan(from: _from, to: _to);
      vm.select(1);
      await pumpEventQueue();
      vm.select(1);
      await pumpEventQueue();
      expect(vm.state.selected, 1);
      expect(repo.etaCalls, ['D10', 'D15']);
    });

    test('sin red muestra un error que se puede reintentar', () async {
      final repo = FakeTripRepo()..planError = const NetworkFailure();
      final vm = _vm(repo);
      await vm.plan(from: _from, to: _to);
      expect(vm.state.status, TripPlanStatus.error);
      expect(vm.state.error, contains('Sin conexión'));
      repo.planError = null;
      await vm.retry();
      expect(vm.state.status, TripPlanStatus.ready);
    });

    test('sin itinerarios queda vacío', () async {
      final repo = FakeTripRepo()..gate = Completer();
      final vm = _vm(repo);
      final future = vm.plan(from: _from, to: _to);
      repo.gate!.complete(const TripPlanDto([]));
      await future;
      expect(vm.state.status, TripPlanStatus.empty);
    });

    test('close descarta una respuesta que llega tarde', () async {
      final repo = FakeTripRepo()..gate = Completer();
      final vm = _vm(repo);
      final future = vm.plan(from: _from, to: _to);
      vm.close();
      repo.gate!.complete(samplePlan);
      await future;
      expect(vm.state.status, TripPlanStatus.idle);
      expect(vm.state.isOpen, isFalse);
    });
  });

  group('TripPlanSheet', () {
    Future<List<Object>> pumpSheet(
      WidgetTester tester,
      TripPlanState state, {
      double textScale = 1,
      double height = 844,
      FollowedLine? followed,
    }) async {
      tester.view.physicalSize = Size(1170, height * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final events = <Object>[];
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(390, height),
              textScaler: TextScaler.linear(textScale),
            ),
            child: Scaffold(
              body: Stack(
                children: [
                  Positioned.fill(
                    child: TripPlanSheet(
                      state: state,
                      onSelect: events.add,
                      onRetry: () => events.add('retry'),
                      onClose: () => events.add('close'),
                      onOpenRoute: (leg) => events.add(leg.routeCode),
                      followed: followed,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      return events;
    }

    Future<TripPlanState> readyState() async {
      final vm = _vm(FakeTripRepo());
      await vm.plan(from: _from, to: _to, toLabel: 'Plaza Naranja');
      await pumpEventQueue();
      return vm.state;
    }

    testWidgets('muestra las opciones agrupadas y la elegida en detalle', (
      tester,
    ) async {
      final state = await tester.runAsync(readyState);
      // Alto de sobra para que las dos opciones quepan sin arrastrar.
      final events = await pumpSheet(tester, state!, height: 2000);
      expect(find.text('2 formas de llegar'), findsOneWidget);
      expect(find.text('Hasta Plaza Naranja'), findsOneWidget);
      expect(find.text('Opción 1 de 2'), findsOneWidget);
      expect(find.text('En el mapa'), findsOneWidget);
      expect(
        find.textContaining('El Molino', findRichText: true),
        findsOneWidget,
      );
      expect(find.textContaining('Directo · '), findsOneWidget);
      expect(find.textContaining('Próximo bus en 6 min'), findsOneWidget);

      await tester.tap(find.text('Los Faroles → Plaza Naranja'));
      await tester.tap(find.byTooltip('Cerrar formas de llegar'));
      await tester.tap(find.text('Opción 2 de 2'));
      expect(events, ['D10', 'close', 1]);
    });

    testWidgets('la línea seguida dice en corto si hay buses o no hay GPS', (
      tester,
    ) async {
      final state = await tester.runAsync(readyState);
      await pumpSheet(
        tester,
        state!,
        height: 2000,
        followed: const FollowedLine('D10', FollowedLineLive.noGps, 0),
      );
      expect(find.text('Sin GPS en vivo'), findsOneWidget);

      await pumpSheet(
        tester,
        state,
        height: 2000,
        followed: const FollowedLine('D10', FollowedLineLive.live, 2),
      );
      expect(find.text('2 buses en vivo en el mapa'), findsOneWidget);
      expect(find.text('Sin GPS en vivo'), findsNothing);

      // Otra línea: la tarjeta de la D10 no muestra nada extra.
      await pumpSheet(
        tester,
        state,
        height: 2000,
        followed: const FollowedLine('D90', FollowedLineLive.noGps, 0),
      );
      expect(find.text('Sin GPS en vivo'), findsNothing);
    });

    testWidgets('la opción elegida se pliega y despliega', (tester) async {
      final state = await tester.runAsync(readyState);
      await pumpSheet(tester, state!, height: 2000);
      expect(
        find.text('Toca una línea para ver su recorrido y sus buses en vivo'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Ocultar detalles'));
      await tester.pump();
      expect(find.text('Los Faroles → Plaza Naranja'), findsNothing);
      expect(find.textContaining('Directo · '), findsOneWidget);
      await tester.tap(find.byTooltip('Ver detalles'));
      await tester.pump();
      expect(find.text('Los Faroles → Plaza Naranja'), findsOneWidget);
    });

    testWidgets('cargando: título en la cabecera y skeleton sin ruedita', (
      tester,
    ) async {
      await pumpSheet(
        tester,
        const TripPlanState(status: TripPlanStatus.loading),
      );
      expect(find.text('Buscando formas de llegar…'), findsOneWidget);
      expect(find.byType(SkeletonGroup), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('error con botón Reintentar', (tester) async {
      final events = await pumpSheet(
        tester,
        const TripPlanState(
          status: TripPlanStatus.error,
          error: 'No pudimos calcular las formas de llegar.',
        ),
      );
      expect(
        find.text('No pudimos calcular las formas de llegar.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Reintentar'));
      expect(events, ['retry']);
    });

    testWidgets('accesible: botones de 48 y opciones con nombre', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final state = await tester.runAsync(readyState);
      await pumpSheet(tester, state!);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      expect(
        find.bySemanticsLabel(RegExp(r'^Opción 1 de 2\. Bus D10\. Sube en')),
        findsOneWidget,
      );
      await tester.dragUntilVisible(
        find.text('Opción 2 de 2'),
        find.text('Opción 1 de 2'),
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp(r'^Opción 2 de 2\. Bus D15, luego D25')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('texto al 200 % no desborda', (tester) async {
      final state = await tester.runAsync(readyState);
      await pumpSheet(tester, state!, textScale: 2);
      expect(tester.takeException(), isNull);
    });
  });
}
