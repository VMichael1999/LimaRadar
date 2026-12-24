import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:limaradar/domain/dto/stop_dto.dart';
import 'package:limaradar/domain/dto/route_path_dto.dart';
import 'package:limaradar/domain/dto/route_dto.dart';
import 'package:limaradar/domain/dto/route_eta_dto.dart';
import 'package:limaradar/domain/dto/walk_path_dto.dart';
import 'package:limaradar/domain/repositories/routes_repository.dart';
import 'package:limaradar/domain/repositories/walk_path_repository.dart';
import 'package:limaradar/domain/rules/route_rules.dart';
import 'package:limaradar/presentation/theme/app_theme.dart';
import 'package:limaradar/presentation/views/home/routes/route_details_view.dart';
import 'package:limaradar/presentation/views/home/home_providers.dart';
import 'package:limaradar/presentation/views/home/map/walk_path_provider.dart';
import 'package:limaradar/presentation/widgets/transit/route_sheet.dart';

const _user = LatLng(-12, -77);
const _route = RouteDto(
  companyId: 1,
  companyName: 'Colibrí',
  id: 1,
  name: 'D10',
  code: 'D10',
  endpoints: 'Los Faroles - Plaza Naranja',
);

/// Solo vuelta: cuatro paraderos, el tercero a ~780 m del usuario.
class _Routes implements RoutesRepository {
  _Routes(this.eta);

  final RouteEtaDto? eta;

  @override
  Future<List<RouteDto>> getRoutes() async => const [_route];

  @override
  Future<List<RoutePathDto>> getPaths(RouteDto route) async => const [
    RoutePathDto(
      id: 1,
      side: 'B',
      points: [LatLng(-12.03, -77), LatLng(-11.98, -77)],
    ),
  ];

  @override
  Future<List<StopDto>> getStops(RouteDto route) async => [
    for (final (name, lat, time) in const [
      ('EL MOLINO B', -12.03, '08:49'),
      ('LA PÉRGOLA B', -12.02, '08:50'),
      ('EL RELOJ B', -12.007, '08:53'),
      ('LA FUENTE', -11.98, '08:57'),
    ])
      StopDto(
        name: name,
        position: LatLng(lat, -77),
        side: 'B',
        scheduledTime: time,
      ),
  ];

  @override
  Future<RouteEtaDto?> getRouteEta(
    RouteDto route, {
    required LatLng from,
    required LatLng to,
  }) async => eta;
}

/// ~780 m por las calles: 10 min a pie.
class _Walks implements WalkPathRepository {
  @override
  Future<WalkPathDto> between(LatLng from, LatLng to) async =>
      WalkPathDto([from, to]);
}

Future<void> _pump(
  WidgetTester tester,
  RouteEtaDto? eta, {
  Size size = const Size(400, 860),
  double textScale = 1,
  LatLng user = _user,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        routesRepositoryProvider.overrideWithValue(_Routes(eta)),
        walkPathRepositoryProvider.overrideWithValue(_Walks()),
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        home: RouteDetailsView(route: _route, userLocation: user),
      ),
    ),
  );
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  test('el nombre pierde solo el lado que repite la cabecera', () {
    expect(stopNameWithoutSide('EL RELOJ B', 'B'), 'EL RELOJ');
    expect(stopNameWithoutSide('EL BALCÓN A ', 'A'), 'EL BALCÓN');
    expect(stopNameWithoutSide('EL RELOJ B', 'A'), 'EL RELOJ B');
    expect(stopNameWithoutSide('LAS PALMAS', 'A'), 'LAS PALMAS');
    expect(stopNameWithoutSide('B', 'B'), 'B');
  });

  testWidgets('la tarjeta junta el paradero, la caminata y el próximo bus', (
    tester,
  ) async {
    await _pump(
      tester,
      const RouteEtaDto(minutes: 8, stopName: 'EL RELOJ B', plate: 'DMO-101'),
    );
    final card = find.ancestor(
      of: find.text('EL RELOJ'),
      matching: find.byType(TimelineStop),
    );
    Finder inCard(String text) =>
        find.descendant(of: card, matching: find.textContaining(text));
    expect(inCard('10 min a pie · 780 m'), findsOneWidget);
    expect(inCard('Próximo bus'), findsOneWidget);
    expect(inCard('8 min'), findsOneWidget);
    expect(inCard('DMO-101'), findsOneWidget);
    // Tarda 10 min en llegar y el bus pasa en 8.
    expect(inCard('No llegas a este caminando'), findsOneWidget);
    // La hora programada no compite con la llegada en vivo.
    expect(find.text('08:53'), findsNothing);
    expect(find.text('08:57'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('si da tiempo no avisa, y dice a dónde llega si es otro', (
    tester,
  ) async {
    await _pump(tester, const RouteEtaDto(minutes: 14, stopName: 'EL RELOJ B'));
    expect(find.text('14 min'), findsOneWidget);
    expect(find.textContaining('No llegas'), findsNothing);
    expect(find.textContaining('Llega a'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await _pump(tester, const RouteEtaDto(minutes: 3, stopName: 'LA FUENTE'));
    expect(find.text('Llega a LA FUENTE'), findsOneWidget);
    // Los minutos son hasta otro paradero: no se comparan con la caminata.
    expect(find.textContaining('No llegas'), findsNothing);
  });

  testWidgets('sin datos de llegada queda la hora programada', (tester) async {
    await _pump(tester, null);
    expect(find.text('Próximo bus'), findsNothing);
    expect(find.text('08:53'), findsOneWidget);
  });

  testWidgets('en horizontal los minutos van antes que el aviso', (
    tester,
  ) async {
    await _pump(
      tester,
      const RouteEtaDto(minutes: 2, stopName: 'EL RELOJ B', plate: 'DMO-102'),
      size: const Size(860, 400),
    );
    final time = tester.getRect(find.text('2 min'));
    final note = tester.getRect(find.text('No llegas a este caminando'));
    expect(time.bottom, lessThanOrEqualTo(note.top));
  });

  testWidgets('en el paradero no dice «0 m»', (tester) async {
    await _pump(tester, null, user: const LatLng(-12.00705, -77));
    expect(find.text('Estás en este paradero'), findsOneWidget);
    expect(find.textContaining('0 m'), findsNothing);
  });

  for (final (name, size, scale) in [
    ('con texto grande', const Size(320, 700), 1.6),
    ('en horizontal', const Size(860, 400), 1.0),
  ]) {
    testWidgets('la tarjeta cabe $name', (tester) async {
      await _pump(
        tester,
        const RouteEtaDto(
          minutes: 75,
          stopName: 'EL RELOJ B',
          plate: 'DMO-103',
        ),
        size: size,
        textScale: scale,
      );
      expect(find.text('1 h 15 min'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
