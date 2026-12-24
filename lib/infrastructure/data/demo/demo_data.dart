import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../domain/dto/place_suggestion_dto.dart';

/// Datos de ejemplo de la app. Empresas, rutas, paraderos, placas y horarios
/// son inventados; solo las coordenadas caen sobre avenidas de Lima para que
/// el mapa se vea creíble.

class DemoCompany {
  const DemoCompany(this.id, this.name, this.alias);

  final int id;
  final String name;
  final String alias;
}

/// Bus de ejemplo: [start] es la fracción de la vuelta completa (ida y
/// regreso) en la que arranca.
class DemoBus {
  const DemoBus(this.plate, this.fleetNumber, this.start);

  final String plate;
  final int fleetNumber;
  final double start;
}

class DemoRoute {
  const DemoRoute({
    required this.id,
    required this.company,
    required this.name,
    required this.code,
    required this.from,
    required this.to,
    required this.path,
    required this.stops,
    this.buses = const [],
    this.speedKmh = 25,
    this.inCatalog = true,
  });

  final int id;
  final DemoCompany company;
  final String name;
  final String code;
  final String from;
  final String to;

  /// Trazado de la ida; la vuelta es el mismo al revés.
  final List<LatLng> path;

  /// Nombres de los paraderos, repartidos a la misma distancia entre sí.
  final List<String> stops;
  final List<DemoBus> buses;

  /// La misma para todos sus buses: así no se juntan con el tiempo.
  final double speedKmh;

  /// Las que están fuera del catálogo solo salen en «Formas de llegar».
  final bool inCatalog;
}

/// Ubicación fija del usuario.
const LatLng demoUserLocation = LatLng(-12.1102, -77.0312);

const _colibri = DemoCompany(1, 'Empresa de Transportes Colibrí', 'Colibrí');
const _vicuna = DemoCompany(2, 'Expreso Vicuña', 'Vicuña');
const _lucuma = DemoCompany(3, 'Línea Lúcuma', 'Lúcuma');
const _marea = DemoCompany(4, 'Buses Marea', 'Marea');

const List<DemoRoute> demoRoutes = [
  DemoRoute(
    id: 101,
    company: _colibri,
    name: 'D10',
    code: 'D10',
    from: 'Los Faroles',
    to: 'Plaza Naranja',
    path: [
      LatLng(-12.1255, -77.0295),
      LatLng(-12.1195, -77.0290),
      LatLng(-12.1135, -77.0301),
      LatLng(-12.1030, -77.0318),
      LatLng(-12.0915, -77.0337),
      LatLng(-12.0855, -77.0347),
      LatLng(-12.0765, -77.0361),
      LatLng(-12.0690, -77.0370),
      LatLng(-12.0600, -77.0375),
      LatLng(-12.0530, -77.0385),
    ],
    stops: [
      'Los Faroles',
      'El Molino',
      'Los Girasoles',
      'La Pérgola',
      'El Reloj',
      'Las Acacias',
      'La Fuente',
      'Los Álamos',
      'El Balcón',
      'Plaza Naranja',
    ],
    buses: [
      DemoBus('DMO-101', 11, 0.05),
      DemoBus('DMO-102', 12, 0.20),
      DemoBus('DMO-103', 13, 0.44),
      DemoBus('DMO-104', 14, 0.61),
      DemoBus('DMO-105', 15, 0.83),
    ],
  ),
  DemoRoute(
    id: 102,
    company: _colibri,
    name: 'D15',
    code: 'D15',
    from: 'Mirador del Sur',
    to: 'Los Faroles',
    path: [
      LatLng(-12.1290, -76.9790),
      LatLng(-12.1283, -76.9900),
      LatLng(-12.1285, -77.0005),
      LatLng(-12.1278, -77.0100),
      LatLng(-12.1272, -77.0185),
      LatLng(-12.1262, -77.0255),
      LatLng(-12.1255, -77.0295),
    ],
    stops: [
      'Mirador del Sur',
      'Las Retamas',
      'El Trébol',
      'La Glorieta',
      'Los Jazmines',
      'Puente Verde',
      'Los Faroles',
    ],
    buses: [
      DemoBus('DMO-151', 51, 0.06),
      DemoBus('DMO-152', 52, 0.35),
      DemoBus('DMO-153', 53, 0.72),
    ],
  ),
  DemoRoute(
    id: 201,
    company: _vicuna,
    name: 'D20',
    code: 'D20',
    from: 'Alameda Central',
    to: 'Colina Azul',
    path: [
      LatLng(-12.0951, -77.0542),
      LatLng(-12.0939, -77.0450),
      LatLng(-12.0924, -77.0334),
      LatLng(-12.0912, -77.0245),
      LatLng(-12.0899, -77.0130),
      LatLng(-12.0885, -77.0035),
      LatLng(-12.0867, -76.9920),
      LatLng(-12.0852, -76.9780),
    ],
    stops: [
      'Alameda Central',
      'Los Olivares',
      'Los Nogales',
      'El Arco',
      'Las Magnolias',
      'Torre Blanca',
      'El Puquial',
      'Colina Azul',
    ],
    buses: [
      DemoBus('DMO-201', 21, 0.06),
      DemoBus('DMO-202', 22, 0.26),
      DemoBus('DMO-203', 23, 0.55),
      DemoBus('DMO-204', 24, 0.77),
    ],
  ),
  DemoRoute(
    id: 202,
    company: _vicuna,
    name: 'D25',
    code: 'D25',
    from: 'Paseo del Mar',
    to: 'Plaza Naranja',
    path: [
      LatLng(-12.0971, -77.0720),
      LatLng(-12.0865, -77.0632),
      LatLng(-12.0752, -77.0540),
      LatLng(-12.0664, -77.0468),
      LatLng(-12.0601, -77.0414),
      LatLng(-12.0598, -77.0378),
      LatLng(-12.0530, -77.0385),
    ],
    stops: [
      'Paseo del Mar',
      'La Ribera',
      'Los Ficus',
      'El Quiosco',
      'Las Palmas',
      'La Rotonda',
      'Plaza Naranja',
    ],
    buses: [
      DemoBus('DMO-251', 61, 0.06),
      DemoBus('DMO-252', 62, 0.35),
      DemoBus('DMO-253', 63, 0.72),
    ],
  ),
  DemoRoute(
    id: 301,
    company: _lucuma,
    name: 'D30',
    code: 'D30',
    from: 'Los Faroles',
    to: 'Alameda Central',
    path: [
      LatLng(-12.1255, -77.0295),
      LatLng(-12.1192, -77.0290),
      LatLng(-12.1190, -77.0369),
      LatLng(-12.1103, -77.0369),
      LatLng(-12.1073, -77.0372),
      LatLng(-12.1071, -77.0379),
      LatLng(-12.1060, -77.0390),
      LatLng(-12.1026, -77.0385),
      LatLng(-12.1000, -77.0379),
      LatLng(-12.0989, -77.0372),
      LatLng(-12.0965, -77.0356),
      LatLng(-12.0926, -77.0344),
      LatLng(-12.0939, -77.0450),
      LatLng(-12.0951, -77.0542),
    ],
    stops: [
      'Los Faroles',
      'La Bajada',
      'Los Tulipanes',
      'El Olivo',
      'La Terraza',
      'Alameda Central',
    ],
    buses: [
      DemoBus('DMO-301', 31, 0.06),
      DemoBus('DMO-302', 32, 0.35),
      DemoBus('DMO-303', 33, 0.72),
    ],
  ),
  // Sin buses: así se ve una ruta que no transmite.
  DemoRoute(
    id: 401,
    company: _marea,
    name: 'D40',
    code: 'D40',
    from: 'Paseo del Mar',
    to: 'Alameda Central',
    path: [
      LatLng(-12.0971, -77.0720),
      LatLng(-12.0981, -77.0690),
      LatLng(-12.0987, -77.0670),
      LatLng(-12.1005, -77.0623),
      LatLng(-12.1010, -77.0605),
      LatLng(-12.1016, -77.0593),
      LatLng(-12.1028, -77.0584),
      LatLng(-12.1011, -77.0575),
      LatLng(-12.0995, -77.0566),
      LatLng(-12.0966, -77.0549),
      LatLng(-12.0951, -77.0542),
    ],
    stops: ['Paseo del Mar', 'El Faro', 'Las Gaviotas', 'Alameda Central'],
  ),
  // Fuera del catálogo y sin buses: «Sin GPS en vivo» en el viaje.
  DemoRoute(
    id: 901,
    company: _marea,
    name: 'D90',
    code: 'D90',
    from: 'Las Lomas',
    to: 'El Obelisco',
    path: [
      LatLng(-12.1190, -77.0265),
      LatLng(-12.1080, -77.0255),
      LatLng(-12.0980, -77.0250),
      LatLng(-12.0908, -77.0245),
      LatLng(-12.0800, -77.0275),
      LatLng(-12.0700, -77.0330),
      LatLng(-12.0600, -77.0365),
    ],
    stops: [
      'Las Lomas',
      'El Viaducto',
      'Las Dalias',
      'Los Sauces',
      'Los Pinos',
      'La Estación',
      'El Obelisco',
    ],
    inCatalog: false,
  ),
];

/// Lugares que conoce la búsqueda.
const List<PlaceSuggestionDto> demoPlaces = [
  PlaceSuggestionDto(
    placeId: 'p1',
    displayName: 'Plaza Naranja, Zona Centro, Lima, Perú',
    latitude: -12.0532,
    longitude: -77.0378,
  ),
  PlaceSuggestionDto(
    placeId: 'p2',
    displayName: 'Parque La Fuente, Zona Centro, Lima, Perú',
    latitude: -12.0702,
    longitude: -77.0358,
  ),
  PlaceSuggestionDto(
    placeId: 'p3',
    displayName: 'Museo Colina Azul, Zona Este, Lima, Perú',
    latitude: -12.0858,
    longitude: -76.9795,
  ),
  PlaceSuggestionDto(
    placeId: 'p4',
    displayName: 'Biblioteca Torre Blanca, Zona Este, Lima, Perú',
    latitude: -12.0872,
    longitude: -77.0040,
  ),
  PlaceSuggestionDto(
    placeId: 'p5',
    displayName: 'Mercado Los Faroles, Zona Sur, Lima, Perú',
    latitude: -12.1200,
    longitude: -77.0300,
  ),
  PlaceSuggestionDto(
    placeId: 'p6',
    displayName: 'Terminal Mirador del Sur, Zona Sur, Lima, Perú',
    latitude: -12.1282,
    longitude: -76.9805,
  ),
  PlaceSuggestionDto(
    placeId: 'p7',
    displayName: 'Malecón Paseo del Mar, Zona Oeste, Lima, Perú',
    latitude: -12.0978,
    longitude: -77.0712,
  ),
  PlaceSuggestionDto(
    placeId: 'p8',
    displayName: 'Avenida Alameda Central, Zona Oeste, Lima, Perú',
    latitude: -12.0950,
    longitude: -77.0532,
  ),
];
