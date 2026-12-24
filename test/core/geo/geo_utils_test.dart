import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:limaradar/core/geo/geo_utils.dart';

void main() {
  test('normaliza latitud fuera de rango', () {
    final point = normalizeLatLng(120.0, 0.0);
    expect(point.latitude, 90.0);
  });

  test('envuelve la longitud a [-180, 180)', () {
    expect(normalizeLatLng(0.0, 190.0).longitude, closeTo(-170.0, 1e-9));
    expect(normalizeLatLng(0.0, -190.0).longitude, closeTo(170.0, 1e-9));
  });

  test('calcula distancia aproximada entre dos puntos', () {
    const lima = LatLng(-12.0464, -77.0428);
    const callao = LatLng(-12.0566, -77.1181);
    expect(distanceMeters(lima, callao), closeTo(8267, 150));
  });

  test('interpola entre dos puntos', () {
    const a = LatLng(0, 0);
    const b = LatLng(10, 20);
    final mid = interpolateLatLng(a, b, 0.5);
    expect(mid.latitude, closeTo(5, 1e-9));
    expect(mid.longitude, closeTo(10, 1e-9));
  });

  test('calcula rumbo hacia el norte', () {
    const a = LatLng(0, 0);
    const b = LatLng(1, 0);
    expect(headingDegrees(a, b), closeTo(0, 0.1));
  });

  test('pointsAlong reparte puntos cada N metros y cierra en el final', () {
    const a = LatLng(-12.0, -77.0);
    const b = LatLng(-12.0009, -77.0); // ~100 m al sur
    final points = pointsAlong(const [a, b], 20);
    expect(points.first, a);
    expect(points.last, b);
    expect(points.length, inInclusiveRange(5, 7));
    for (var i = 1; i < points.length - 1; i++) {
      expect(distanceMeters(points[i - 1], points[i]), closeTo(20, 0.5));
    }
  });

  test('pointsAlong respeta el máximo de puntos', () {
    const a = LatLng(-12.0, -77.0);
    const b = LatLng(-12.09, -77.0); // ~10 km
    expect(pointsAlong(const [a, b], 1, maxPoints: 50).length, lessThan(52));
  });

  test('metersPerPoint se divide entre dos por cada nivel de zoom', () {
    final z15 = metersPerPoint(15, -12);
    expect(metersPerPoint(16, -12), closeTo(z15 / 2, 1e-9));
    expect(z15, closeTo(4.68, 0.05));
  });

  test('distanceToPathMeters mide al tramo más cercano, no a los vértices', () {
    const path = [LatLng(-12.0, -77.0), LatLng(-12.1, -77.0)];
    // A mitad del tramo y 0,01° al este (~1,09 km): lejos de ambos vértices.
    expect(
      distanceToPathMeters(const LatLng(-12.05, -76.99), path),
      closeTo(1088, 5),
    );
    // Más allá del final cuenta la distancia al extremo.
    expect(
      distanceToPathMeters(const LatLng(-12.11, -77.0), path),
      closeTo(distanceMeters(const LatLng(-12.11, -77.0), path.last), 1),
    );
    expect(distanceToPathMeters(const LatLng(0, 0), const []), double.infinity);
  });
}
