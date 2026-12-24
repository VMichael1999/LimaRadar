import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:limaradar/domain/dto/trip_plan_dto.dart';

TripPlaceDto _place(String name, double latitude) =>
    TripPlaceDto(name: name, position: LatLng(latitude, -77.03));

final origin = _place('Tu ubicación', -12.12);
final destination = _place('Destino', -12.05);

TripLegDto walk(TripPlaceDto from, TripPlaceDto to) =>
    TripLegDto(mode: TripLegMode.walk, from: from, to: to);

TripLegDto _bus(String code, String name, TripPlaceDto from, TripPlaceDto to) =>
    TripLegDto(
      mode: TripLegMode.bus,
      from: from,
      to: to,
      routeShortName: code,
      routeName: name,
      agencyName: 'Colibrí',
    );

TripItineraryDto _direct(TripPlaceDto board) {
  final alight = _place('Los Álamos', -12.053);
  return TripItineraryDto([
    walk(origin, board),
    _bus('D10', 'Los Faroles → Plaza Naranja', board, alight),
    walk(alight, destination),
  ]);
}

final _change = _place('La Rotonda', -12.09);
final _quiosk = _place('El Quiosco', -12.118);
final _fountain = _place('La Fuente', -12.051);

/// Un transbordo, la D10 desde dos paraderos distintos y solo a pie.
final samplePlan = TripPlanDto([
  TripItineraryDto([
    walk(origin, _quiosk),
    _bus('D15', 'Mirador del Sur → Los Faroles', _quiosk, _change),
    _bus('D25', 'Paseo del Mar → Plaza Naranja', _change, _fountain),
    walk(_fountain, destination),
  ]),
  _direct(_place('La Pérgola', -12.105)),
  _direct(_place('El Molino', -12.117)),
  TripItineraryDto([walk(origin, destination)]),
]);
