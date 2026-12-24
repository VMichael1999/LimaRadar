import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:limaradar/core/geo/geo_utils.dart';
import 'package:limaradar/domain/dto/trip_plan_dto.dart';
import 'package:limaradar/domain/rules/trip_options.dart';
import 'package:limaradar/presentation/views/home/trip/trip_plan_sheet.dart';

import '../fixtures/trip_fixtures.dart';

void main() {
  final options = buildTripOptions(samplePlan);

  group('buildTripOptions', () {
    test('agrupa por secuencia de buses y se queda con menos caminata', () {
      expect(options.map((o) => o.itinerary.signature), ['D10', 'D15>D25']);
      expect(options.first.boardAt!.name, 'El Molino');
      expect(options.first.alightAt!.name, 'Los Álamos');
    });

    test('ordena por transbordos y quita «solo a pie» si hay buses', () {
      expect(options.map((o) => o.transfers), [0, 1]);
      expect(options.any((o) => o.walkOnly), isFalse);
    });

    test('si no hay buses, ofrece ir a pie', () {
      final only = buildTripOptions(
        TripPlanDto([
          TripItineraryDto([walk(origin, destination)]),
        ]),
      );
      expect(only.single.walkOnly, isTrue);
      expect(tripSummary(only.single), startsWith('Solo a pie · '));
    });

    test('respeta el máximo', () {
      expect(buildTripOptions(samplePlan, max: 1), hasLength(1));
    });
  });

  group('textos', () {
    test('resumen con transbordos y distancias', () {
      expect(
        tripSummary(options.first),
        matches(r'^Directo · .+ a pie · .+ en bus$'),
      );
      expect(tripSummary(options.last), startsWith('1 transbordo · '));
    });

    test('lectura para VoiceOver', () {
      expect(
        tripSpokenSummary(options.last),
        startsWith(
          'Bus D15, luego D25. Sube en El Quiosco, baja en La Fuente.',
        ),
      );
    });

    test('minutos a pie a 80 m/min, mínimo 1', () {
      expect(walkMinutes(0), 0);
      expect(walkMinutes(30), 1);
      expect(walkMinutes(1600), 20);
    });
  });

  test('pathMidpoint cae a mitad de distancia, no del número de puntos', () {
    const path = [LatLng(0, 0), LatLng(0, 0.001), LatLng(0, 0.004)];
    final mid = pathMidpoint(path);
    expect(mid.latitude, closeTo(0, 1e-9));
    expect(mid.longitude, closeTo(0.002, 1e-6));
    expect(pathMidpoint(const [LatLng(1, 2)]), const LatLng(1, 2));
  });
}
