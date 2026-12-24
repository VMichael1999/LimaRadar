import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:limaradar/core/geo/geo_utils.dart';
import 'package:limaradar/domain/dto/place_suggestion_dto.dart';
import 'package:limaradar/domain/dto/route_dto.dart';
import 'package:limaradar/domain/dto/walk_path_dto.dart';

void main() {
  test('PlaceSuggestionDto separa el nombre del resto', () {
    const place = PlaceSuggestionDto(
      placeId: '1',
      displayName: 'Plaza Naranja, Zona Centro, Lima, Perú',
      latitude: -12,
      longitude: -77,
    );
    expect(place.title, 'Plaza Naranja');
    expect(place.subtitle, 'Zona Centro, Lima');
  });

  test('RouteDto usa el alias y, sin extremos, el nombre', () {
    const route = RouteDto(
      companyId: 1,
      companyName: 'Empresa de Transportes Colibrí',
      companyAlias: 'Colibrí',
      id: 9,
      name: 'D10',
    );
    expect(route.companyLabel, 'Colibrí');
    expect(route.title, 'Ruta D10');
  });

  test('en línea recta no se dan minutos a pie', () {
    const from = LatLng(-12, -77), to = LatLng(-12.007, -77);
    final straight = WalkPathDto.straight(from, to);
    expect(straight.meters, distanceMeters(from, to));
    expect(straight.minutes, isNull);
    expect(WalkPathDto(const [from, to]).minutes, 10);
  });
}
