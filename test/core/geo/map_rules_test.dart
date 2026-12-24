import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:limaradar/core/geo/map_rules.dart';

void main() {
  const origin = LatLng(-12.0, -77.0);
  // 0.001° de latitud ≈ 111 m.
  LatLng north(double meters) => LatLng(-12.0 + meters / 111195, -77.0);

  test('«Buscar en esta zona» solo a más de 800 m de la última consulta', () {
    expect(
      shouldOfferSearchHere(lastQueryCenter: origin, cameraCenter: north(700)),
      isFalse,
    );
    expect(
      shouldOfferSearchHere(lastQueryCenter: origin, cameraCenter: north(900)),
      isTrue,
    );
    expect(
      shouldOfferSearchHere(lastQueryCenter: null, cameraCenter: north(900)),
      isFalse,
    );
  });

  test('«Estás lejos» a más de 500 m del usuario', () {
    expect(isFarFromUser(user: origin, cameraCenter: north(400)), isFalse);
    expect(isFarFromUser(user: origin, cameraCenter: north(600)), isTrue);
    expect(isFarFromUser(user: null, cameraCenter: north(600)), isFalse);
  });

  test('nearestFirst ordena por distancia y corta', () {
    final items = [north(300), north(100), north(200)];
    expect(nearestFirst(items, origin, (p) => p, max: 2), [
      north(100),
      north(200),
    ]);
  });
}
