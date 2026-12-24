import 'package:flutter/widgets.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/geo/geo_utils.dart';
import 'map_icons.dart';

/// Separación entre puntitos, en puntos de pantalla.
const double _dotGap = 14;

/// Tramo a pie: puntitos redondos como marcadores, repartidos según [zoom]. El
/// patrón «dot» de la polilínea no se ve en iOS (el plugin mide los huecos en
/// metros y el punto en 0).
Set<Marker> walkDots({
  required String idPrefix,
  required List<LatLng> path,
  required double zoom,
  required BitmapDescriptor? icon,
}) {
  if (icon == null || path.isEmpty) return const {};
  final step = metersPerPoint(zoom, path.first.latitude) * _dotGap;
  return {
    for (final (i, point) in pointsAlong(path, step).indexed)
      Marker(
        markerId: MarkerId('${idPrefix}_dot_$i'),
        position: point,
        icon: icon,
        anchor: const Offset(0.5, 0.5),
        zIndexInt: 2,
        consumeTapEvents: true,
      ),
  };
}

/// Burbuja «N min» a mitad del tramo a pie.
Marker? walkTimeMarker({
  required String id,
  required List<LatLng> path,
  required int minutes,
  required MapIcons icons,
}) {
  final icon = icons.walkBubble(minutes);
  if (icon == null) return null;
  return Marker(
    markerId: MarkerId(id),
    position: pathMidpoint(path),
    icon: icon,
    anchor: MapIcons.bubbleAnchor,
    zIndexInt: 7,
    consumeTapEvents: true,
  );
}
