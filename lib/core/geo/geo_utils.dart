import 'dart:math' as math;
import 'dart:ui' show Size;

import 'package:google_maps_flutter/google_maps_flutter.dart';

const double _earthRadiusMeters = 6371000.0;

/// Recorta la latitud a [-90, 90] y envuelve la longitud a [-180, 180).
LatLng normalizeLatLng(double latitude, double longitude) {
  final lat = latitude.clamp(-90.0, 90.0).toDouble();
  var lng = longitude % 360.0;
  if (lng >= 180.0) lng -= 360.0;
  if (lng < -180.0) lng += 360.0;
  return LatLng(lat, lng);
}

/// Distancia Haversine en metros.
double distanceMeters(LatLng a, LatLng b) {
  final dLat = _radians(b.latitude - a.latitude);
  final dLng = _radians(b.longitude - a.longitude);
  final h =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_radians(a.latitude)) *
          math.cos(_radians(b.latitude)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  return 2 * _earthRadiusMeters * math.asin(math.min(1.0, math.sqrt(h)));
}

/// El más cercano a [user] entre [items], si está a [maxMeters] o menos.
({T item, double meters})? nearestWithin<T>(
  Iterable<T> items,
  LatLng? user,
  LatLng Function(T item) positionOf,
  double maxMeters,
) {
  if (user == null) return null;
  ({T item, double meters})? best;
  for (final item in items) {
    final meters = distanceMeters(user, positionOf(item));
    if (meters <= maxMeters && (best == null || meters < best.meters)) {
      best = (item: item, meters: meters);
    }
  }
  return best;
}

/// Largo de una polilínea en metros.
double pathLengthMeters(List<LatLng> path) {
  var total = 0.0;
  for (var i = 1; i < path.length; i++) {
    total += distanceMeters(path[i - 1], path[i]);
  }
  return total;
}

/// Rumbo inicial de [from] a [to] en grados (0..360).
double headingDegrees(LatLng from, LatLng to) {
  final lat1 = _radians(from.latitude);
  final lat2 = _radians(to.latitude);
  final dLng = _radians(to.longitude - from.longitude);
  final y = math.sin(dLng) * math.cos(lat2);
  final x =
      math.cos(lat1) * math.sin(lat2) -
      math.sin(lat1) * math.cos(lat2) * math.cos(dLng);
  final deg = _degrees(math.atan2(y, x));
  return (deg + 360.0) % 360.0;
}

/// Interpolación lineal entre dos puntos con fracción [fraction] en [0, 1].
LatLng interpolateLatLng(LatLng a, LatLng b, double fraction) {
  final f = fraction.clamp(0.0, 1.0);
  return LatLng(
    a.latitude + (b.latitude - a.latitude) * f,
    a.longitude + (b.longitude - a.longitude) * f,
  );
}

double _radians(double degrees) => degrees * math.pi / 180.0;
double _degrees(double radians) => radians * 180.0 / math.pi;

/// Punto a [meters] del inicio de [path]; más allá del final, el último.
LatLng pointAtDistance(List<LatLng> path, double meters) {
  if (path.isEmpty) throw ArgumentError('path vacío');
  var remaining = meters;
  for (var i = 1; i < path.length; i++) {
    final segment = distanceMeters(path[i - 1], path[i]);
    if (segment > 0 && remaining <= segment) {
      return interpolateLatLng(path[i - 1], path[i], remaining / segment);
    }
    remaining -= segment;
  }
  return path.last;
}

/// Trozo de [path] entre [start] y [end] metros desde su inicio.
List<LatLng> subPath(List<LatLng> path, double start, double end) {
  final result = [pointAtDistance(path, start)];
  var at = 0.0;
  for (var i = 1; i < path.length; i++) {
    at += distanceMeters(path[i - 1], path[i]);
    if (at > start && at < end) result.add(path[i]);
  }
  return result..add(pointAtDistance(path, end));
}

/// Punto a mitad de recorrido (por distancia) de una polilínea.
LatLng pathMidpoint(List<LatLng> path) =>
    pointAtDistance(path, pathLengthMeters(path) / 2);

/// Puntos cada [stepMeters] a lo largo de [path] (incluye el primero y el
/// último). Si saldrían más de [maxPoints], se espacian más.
List<LatLng> pointsAlong(
  List<LatLng> path,
  double stepMeters, {
  int maxPoints = 300,
}) {
  if (path.length < 2 || stepMeters <= 0) return [...path];
  var total = 0.0;
  for (var i = 1; i < path.length; i++) {
    total += distanceMeters(path[i - 1], path[i]);
  }
  final step = math.max(stepMeters, total / (maxPoints - 1));
  final result = <LatLng>[path.first];
  var carried = 0.0; // metros recorridos desde el último punto
  for (var i = 1; i < path.length; i++) {
    final a = path[i - 1];
    final b = path[i];
    final segment = distanceMeters(a, b);
    if (segment == 0) continue;
    var at = step - carried;
    while (at <= segment) {
      result.add(interpolateLatLng(a, b, at / segment));
      at += step;
    }
    carried = segment - (at - step);
  }
  // El último punto cae justo en el final del camino.
  if (distanceMeters(result.last, path.last) > step * 0.3) {
    result.add(path.last);
  } else {
    result[result.length - 1] = path.last;
  }
  return result;
}

/// Rectángulo que contiene todos los [points] (al menos uno).
LatLngBounds boundsOf(List<LatLng> points) {
  var south = points.first.latitude, north = south;
  var west = points.first.longitude, east = west;
  for (final p in points) {
    south = math.min(south, p.latitude);
    north = math.max(north, p.latitude);
    west = math.min(west, p.longitude);
    east = math.max(east, p.longitude);
  }
  return LatLngBounds(
    southwest: LatLng(south, west),
    northeast: LatLng(north, east),
  );
}

/// Metros que cubre un punto lógico de pantalla con ese zoom de Google Maps.
double metersPerPoint(double zoom, double latitude) =>
    156543.03392 * math.cos(_radians(latitude)) / math.pow(2, zoom);

/// Zoom con el que [bounds] cabe en un mapa de [size] puntos lógicos, dejando
/// [padding] por lado. Nunca se acerca más de [maxZoom].
double zoomToFit(
  LatLngBounds bounds,
  Size size, {
  double padding = 0,
  double maxZoom = 16,
}) {
  final sw = bounds.southwest, ne = bounds.northeast;
  final latitude = (sw.latitude + ne.latitude) / 2;
  final width = distanceMeters(
    LatLng(latitude, sw.longitude),
    LatLng(latitude, ne.longitude),
  );
  final height = distanceMeters(sw, LatLng(ne.latitude, sw.longitude));
  final needed = math.max(
    width / math.max(1, size.width - 2 * padding),
    height / math.max(1, size.height - 2 * padding),
  );
  if (needed == 0) return maxZoom;
  final zoom = math.log(metersPerPoint(0, latitude) / needed) / math.ln2;
  return zoom.clamp(0.0, maxZoom);
}

/// Distancia en metros de [point] al tramo más cercano de [path].
///
/// Proyecta localmente (equirectangular): de sobra precisa a escala de una
/// ciudad. Con un solo punto es la distancia a ese punto; vacío = infinito.
double distanceToPathMeters(LatLng point, List<LatLng> path) {
  if (path.isEmpty) return double.infinity;
  if (path.length == 1) return distanceMeters(point, path.first);
  final metersPerDegLat = _earthRadiusMeters * math.pi / 180.0;
  final metersPerDegLng = metersPerDegLat * math.cos(_radians(point.latitude));
  double x(LatLng p) => (p.longitude - point.longitude) * metersPerDegLng;
  double y(LatLng p) => (p.latitude - point.latitude) * metersPerDegLat;
  var best = double.infinity;
  for (var i = 1; i < path.length; i++) {
    final ax = x(path[i - 1]), ay = y(path[i - 1]);
    final bx = x(path[i]), by = y(path[i]);
    final dx = bx - ax, dy = by - ay;
    final lengthSquared = dx * dx + dy * dy;
    final t = lengthSquared == 0
        ? 0.0
        : (-(ax * dx + ay * dy) / lengthSquared).clamp(0.0, 1.0);
    final px = ax + dx * t, py = ay + dy * t;
    final d = math.sqrt(px * px + py * py);
    if (d < best) best = d;
  }
  return best;
}
