import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:limaradar/domain/dto/bus_info_dto.dart';
import 'package:limaradar/domain/dto/stop_dto.dart';
import 'package:limaradar/domain/dto/route_dto.dart';
import 'package:limaradar/domain/rules/route_catalog.dart';
import 'package:limaradar/domain/rules/route_rules.dart';

RouteDto route({
  int companyId = 1,
  String companyName = 'Transportes Colibrí',
  String? alias = 'Colibrí',
  int id = 104,
  String name = 'D10',
  String? code = 'D10',
  String? endpoints = 'Los Faroles - Plaza Naranja',
}) => RouteDto(
  companyId: companyId,
  companyName: companyName,
  companyAlias: alias,
  id: id,
  name: name,
  code: code,
  endpoints: endpoints,
);

BusInfoDto bus({
  String plate = 'DMO-101',
  int companyId = 1,
  String routeName = 'D10',
  String side = 'A',
  double lat = -12.05,
  double lng = -77.04,
}) => BusInfoDto(
  latitude: lat,
  longitude: lng,
  plate: plate,
  speed: 20,
  fleetNumber: 1,
  companyId: companyId,
  routeCode: routeName,
  seats: 40,
  side: side,
);

void main() {
  group('matchesBus', () {
    test('misma empresa y código o nombre normalizado', () {
      expect(route().matchesBus(bus(routeName: ' D10 ')), isTrue);
      expect(
        route(code: null, name: 'x1').matchesBus(bus(routeName: 'X1')),
        isTrue,
      );
    });

    test('otra empresa u otra ruta no coincide', () {
      expect(route().matchesBus(bus(companyId: 2)), isFalse);
      expect(route().matchesBus(bus(routeName: 'D15')), isFalse);
      expect(route().matchesBus(bus(routeName: '')), isFalse);
    });
  });

  test('RouteSide.includes', () {
    expect(RouteSide.a.includes('a'), isTrue);
    expect(RouteSide.a.includes('B'), isFalse);
    expect(RouteSide.both.includes(null), isTrue);
  });

  test('closestStop elige el más cercano del lado, esté donde esté', () {
    const user = LatLng(-12.0, -77.0);
    const near = StopDto(
      name: 'cerca',
      position: LatLng(-12.002, -77.0), // ~222 m
      side: 'A',
    );
    const nearer = StopDto(
      name: 'más cerca B',
      position: LatLng(-12.001, -77.0), // ~111 m
      side: 'B',
    );
    const far = StopDto(
      name: 'lejos',
      position: LatLng(-12.01, -77.0), // ~1.1 km
      side: 'A',
    );
    final stops = [near, nearer, far];
    expect(closestStop(stops, user)?.name, 'más cerca B');
    expect(closestStop(stops, user, side: RouteSide.a)?.name, 'cerca');
    expect(closestStop([far], user), same(far));
    expect(closestStop(stops, null), isNull);
  });

  test('routeBuses filtra ruta y lado, ordena y corta en 15', () {
    const origin = LatLng(-12.0, -77.0);
    final incoming = [
      for (var i = 0; i < 20; i++)
        bus(plate: 'P$i', lat: -12.0 - i * 0.001, side: i.isEven ? 'A' : 'B'),
      bus(plate: 'OTRA', routeName: '999'),
    ];
    final both = routeBuses(incoming, route(), RouteSide.both, origin);
    expect(both, hasLength(15));
    expect(both.first.plate, 'P0');
    final onlyB = routeBuses(incoming, route(), RouteSide.b, origin);
    expect(onlyB.every((b) => b.side == 'B'), isTrue);
    expect(onlyB, hasLength(10));
  });

  group('route_catalog', () {
    final routes = [
      route(id: 1, name: 'D10'),
      route(id: 2, name: 'D15', endpoints: 'Mirador del Sur - Los Faroles'),
      route(
        companyId: 2,
        companyName: 'Expreso Vicuña',
        alias: null,
        id: 3,
        name: 'D20',
        code: 'D20',
        endpoints: 'Alameda Central - Colina Azul',
      ),
    ];

    test('agrupa por empresa y ordena por nombre', () {
      final groups = groupRoutesByCompany(routes);
      expect(groups.map((g) => g.label), ['Colibrí', 'Expreso Vicuña']);
      expect(groups.first.routes, hasLength(2));
    });

    test('filtra por empresa, ruta, origen-destino y sin tildes', () {
      final groups = groupRoutesByCompany(routes);
      expect(filterCompanies(groups, 'vicuna').single.companyId, 2);
      expect(filterCompanies(groups, 'D15').single.companyId, 1);
      expect(filterCompanies(groups, 'MIRADOR').single.companyId, 1);
      expect(filterCompanies(groups, ''), hasLength(2));
      expect(filterRoutes(routes, 'cólina').single.id, 3);
      expect(filterRoutes(routes, 'zzz'), isEmpty);
    });

    test('normalizeSearchText quita tildes y colapsa espacios', () {
      expect(normalizeSearchText('  Pérez   Ñaña '), 'perez nana');
    });
  });

  test('routeQueryCenter usa al usuario cerca de la ruta y si no la ruta', () {
    const route = [LatLng(-12.0, -77.0), LatLng(-12.05, -77.0)];
    const near = LatLng(-12.0, -77.005); // ~545 m
    const far = LatLng(-12.0, -77.1); // ~10 km
    expect(routeQueryCenter(near, route, 1000), near);
    expect(routeQueryCenter(far, route, 4000), route.first);
    expect(routeQueryCenter(null, route, 1000), route[1]);
    expect(routeQueryCenter(far, const [], 1000), far);
  });
}
