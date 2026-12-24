import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:limaradar/core/geo/geo_utils.dart';
import 'package:limaradar/domain/dto/bus_info_dto.dart';
import 'package:limaradar/domain/rules/trip_options.dart';
import 'package:limaradar/infrastructure/data/demo/demo_bus_datasource.dart';
import 'package:limaradar/infrastructure/data/demo/demo_data.dart';
import 'package:limaradar/infrastructure/data/demo/demo_fleet.dart';
import 'package:limaradar/infrastructure/data/demo/demo_place_search_datasource.dart';
import 'package:limaradar/infrastructure/data/demo/demo_transit_datasource.dart';

void main() {
  var now = DateTime.utc(2025, 1, 1, 12);
  final fleet = DemoFleet(now: () => now);
  final transit = DemoTransitDataSource(fleet: fleet, latency: Duration.zero);
  const places = DemoPlaceSearchDataSource(latency: Duration.zero);

  setUp(() => now = DateTime.utc(2025, 1, 1, 12));

  LatLng at(BusInfoDto bus) => LatLng(bus.latitude, bus.longitude);

  group('datos', () {
    test('ids, códigos y placas no se repiten', () {
      final plates = [
        for (final route in demoRoutes)
          for (final bus in route.buses) bus.plate,
      ];
      expect(plates.toSet(), hasLength(plates.length));
      expect({for (final r in demoRoutes) r.id}, hasLength(demoRoutes.length));
      expect({
        for (final r in demoRoutes) r.code,
      }, hasLength(demoRoutes.length));
    });
  });

  test('un mismo nombre de paradero es el mismo sitio en todas las rutas', () {
    final seen = <String, LatLng>{};
    for (final route in demoRoutes) {
      for (final direction in DemoFleet.directionsOf(route)) {
        for (final stop in direction.stops) {
          final known = seen.putIfAbsent(stop.name, () => stop.position!);
          expect(
            distanceMeters(known, stop.position!),
            lessThan(100),
            reason: stop.name,
          );
        }
      }
    }
  });

  group('DemoFleet', () {
    test('los buses avanzan sobre su recorrido', () {
      final before = {for (final bus in fleet.buses()) bus.plate: at(bus)};
      now = now.add(const Duration(seconds: 30));
      for (final bus in fleet.buses()) {
        final path = demoRoutes.firstWhere((r) => r.code == bus.routeCode).path;
        expect(distanceToPathMeters(at(bus), path), lessThan(5));
        // A 25 km/h, unos 210 m en 30 s.
        expect(
          distanceMeters(before[bus.plate]!, at(bus)),
          inExclusiveRange(1, 260),
        );
      }
    });

    test('al llegar al final dan la vuelta', () {
      final sides = <String>{};
      for (var i = 0; i < 120; i++) {
        now = now.add(const Duration(minutes: 1));
        sides.add(fleet.buses().first.side);
      }
      expect(sides, {'A', 'B'});
    });
  });

  group('DemoBusDataSource', () {
    test('respeta la zona y la empresa, y calla al desconectar', () {
      fakeAsync((async) {
        final source = DemoBusDataSource(fleet: fleet);
        final frames = <List<BusInfoDto>>[];
        source.buses.listen(frames.add);
        source.connect(
          latitude: demoUserLocation.latitude,
          longitude: demoUserLocation.longitude,
          radiusMeters: 30000,
        );
        async.elapse(const Duration(seconds: 1));
        expect(frames.single, hasLength(fleet.buses().length));

        source.updateQuery(
          latitude: demoUserLocation.latitude,
          longitude: demoUserLocation.longitude,
          radiusMeters: 30000,
          companyId: 2,
        );
        async.elapse(const Duration(seconds: 1));
        expect({for (final bus in frames.last) bus.companyId}, {2});

        source.updateQuery(latitude: 0, longitude: 0, radiusMeters: 3000);
        async.elapse(const Duration(seconds: 1));
        expect(frames.last, isEmpty);

        final count = frames.length;
        source.disconnect();
        async.elapse(const Duration(minutes: 1));
        expect(frames, hasLength(count));
      });
    });
  });

  group('DemoTransitDataSource', () {
    test('el catálogo no trae las rutas de fuera', () async {
      final codes = [for (final r in await transit.getRoutes()) r.code];
      expect(codes, contains('D10'));
      expect(codes, isNot(contains('D90')));
    });

    test('cada ruta tiene ida y vuelta con sus paraderos', () async {
      for (final route in await transit.getRoutes()) {
        final paths = await transit.getPaths(route.id);
        expect(paths.map((p) => p.side), ['A', 'B']);
        final stops = await transit.getStops(route.id);
        for (final stop in stops) {
          final path = paths.firstWhere((p) => p.side == stop.side);
          expect(
            distanceToPathMeters(stop.position!, path.points),
            lessThan(5),
          );
        }
      }
    });

    test('siempre hay un próximo bus, en el sentido del viaje', () async {
      final route = demoRoutes.first;
      final eta = await transit.getEta(
        route.code,
        from: route.path.last,
        to: route.path.first,
      );
      // Hacia el inicio se viaja en la vuelta.
      expect(eta!.side, 'B');
      for (var i = 0; i < 60; i++) {
        now = now.add(const Duration(minutes: 1));
        final next = await transit.getEta(
          route.code,
          from: demoUserLocation,
          to: route.path.last,
        );
        expect(next!.side, 'A');
        expect(next.minutes, inInclusiveRange(0, 15));
      }
    });

    test('hay cómo llegar a todos los lugares de la búsqueda', () async {
      for (final place in demoPlaces) {
        final options = buildTripOptions(
          await transit.planTrip(
            from: demoUserLocation,
            to: LatLng(place.latitude, place.longitude),
          ),
        );
        expect(options, isNotEmpty, reason: place.title);
      }
    });

    test('un tramo en bus une sus dos paraderos por el recorrido', () async {
      final plan = await transit.planTrip(
        from: demoUserLocation,
        to: const LatLng(-12.0532, -77.0378),
      );
      final leg = buildTripOptions(plan).first.busLegs.first;
      expect(distanceMeters(leg.path.first, leg.from.position), lessThan(1));
      expect(distanceMeters(leg.path.last, leg.to.position), lessThan(1));
    });
  });

  group('DemoPlaceSearchDataSource', () {
    test('busca sin tildes ni mayúsculas', () async {
      final found = await places.search('MALECON');
      expect(found.single.title, 'Malecón Paseo del Mar');
      expect(await places.search('zzz'), isEmpty);
    });

    test('da el lugar cercano a un punto, o nada', () async {
      final place = await places.reverse(-12.0533, -77.0379);
      expect(place?.title, 'Plaza Naranja');
      expect(await places.reverse(-12.2, -77.2), isNull);
    });
  });
}
