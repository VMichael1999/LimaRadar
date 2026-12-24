import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:limaradar/domain/dto/bus_info_dto.dart';
import 'package:limaradar/domain/dto/trip_plan_dto.dart';
import 'package:limaradar/domain/dto/route_dto.dart';
import 'package:limaradar/domain/rules/trip_options.dart';

BusInfoDto _bus(
  String plate,
  String route, {
  int company = 1,
  LatLng at = const LatLng(-12.05, -77.04),
}) => BusInfoDto(
  latitude: at.latitude,
  longitude: at.longitude,
  plate: plate,
  speed: 20,
  fleetNumber: 1,
  companyId: company,
  routeCode: route,
  seats: 40,
  side: 'A',
);

const _a = TripPlaceDto(name: 'Origin', position: LatLng(-12.05, -77.04));
const _b = TripPlaceDto(name: 'Destination', position: LatLng(-12.13, -77.03));

TripLegDto _leg(TripLegMode mode, [String? code]) =>
    TripLegDto(mode: mode, from: _a, to: _b, routeShortName: code);

TripOption _option(List<TripLegDto> legs) => TripOption(TripItineraryDto(legs));

List<String> _plates(TripBusFilter filter, List<BusInfoDto> buses) => [
  for (final bus in buses)
    if (filter.matches(bus)) bus.plate,
];

void main() {
  final buses = [
    _bus('DMO-101', 'D10'),
    _bus('DMO-102', 'D10'),
    _bus('DMO-201', 'D20'),
    _bus('DMO-301', 'NOCHE', company: 7),
  ];

  test('deja solo los buses de las rutas de los tramos en bus', () {
    final option = _option([
      _leg(TripLegMode.walk),
      _leg(TripLegMode.bus, 'D10'),
      _leg(TripLegMode.walk),
    ]);
    expect(_plates(TripBusFilter(option, const []), buses), [
      'DMO-101',
      'DMO-102',
    ]);
  });

  test('reconoce el bus por la ruta del catálogo con ese alias', () {
    const route = RouteDto(
      companyId: 7,
      companyName: 'Línea Lúcuma',
      id: 301,
      name: 'NOCHE',
      code: 'D30',
    );
    final option = _option([_leg(TripLegMode.bus, 'D30')]);
    expect(_plates(TripBusFilter(option, const [route]), buses), ['DMO-301']);
  });

  test('con transbordo suma las dos rutas', () {
    final option = _option([
      _leg(TripLegMode.bus, 'D10'),
      _leg(TripLegMode.bus, 'D20'),
    ]);
    expect(_plates(TripBusFilter(option, const []), buses), hasLength(3));
  });

  test('solo a pie no muestra buses', () {
    final filter = TripBusFilter(_option([_leg(TripLegMode.walk)]), const []);
    expect(_plates(filter, buses), isEmpty);
  });

  group('fuera del catálogo (solo por código)', () {
    final option = _option([_leg(TripLegMode.bus, 'D90')]);

    test('acepta el bus del mismo código cerca del tramo', () {
      // ~1 km al oeste del recorrido recto Origin → Destination.
      final near = _bus('NEAR', 'D90', at: const LatLng(-12.09, -77.045));
      expect(TripBusFilter(option, const []).matches(near), isTrue);
    });

    test('descarta el mismo código lejos del tramo (otra empresa)', () {
      // ~8 km del recorrido.
      final far = _bus('FAR', 'D90', at: const LatLng(-12.06, -77.12));
      expect(TripBusFilter(option, const []).matches(far), isFalse);
    });

    test('compara el código sin espacios ni mayúsculas', () {
      final filter = TripBusFilter(
        _option([_leg(TripLegMode.bus, 'd90a')]),
        const [],
      );
      expect(filter.matches(_bus('X', ' D90A ')), isTrue);
      expect(filter.hasRoute('D90a'), isTrue);
      expect(filter.hasRoute('D90'), isFalse);
    });
  });

  test('la ruta del catálogo no depende del pasillo: empresa + código', () {
    const route = RouteDto(
      companyId: 7,
      companyName: 'Línea Lúcuma',
      id: 301,
      name: 'NOCHE',
      code: 'D30',
    );
    final option = _option([_leg(TripLegMode.bus, 'D30')]);
    final far = _bus(
      'FAR',
      'NOCHE',
      company: 7,
      at: const LatLng(-11.9, -77.0),
    );
    expect(TripBusFilter(option, const [route]).matches(far), isTrue);
  });
}
