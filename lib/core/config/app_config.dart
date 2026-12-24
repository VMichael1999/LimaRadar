/// Valores ajustables de la app.
abstract final class AppConfig {
  // ── Buses ──────────────────────────────────────────────────────────

  /// Radio del mapa general, en metros.
  static const int defaultRadiusMeters = 3000;

  /// Radio de los buses en el detalle de una ruta.
  static const int routeRadiusMeters = 4000;

  /// Radio que cubre toda la ciudad, para saber qué rutas tienen buses.
  static const int cityRadiusMeters = 30000;

  /// Máximo de marcadores de bus en el mapa general.
  static const int maxMarkers = 12;

  /// Máximo de marcadores cuando se siguen los buses de una ruta.
  static const int maxSpecificMarkers = 15;

  /// Espera por los buses de una línea fuera del catálogo antes de decir que
  /// no comparte su ubicación.
  static const Duration followedRouteWait = Duration(seconds: 10);

  /// Espera por la lista de buses de toda la ciudad.
  static const Duration companyLiveCheckTimeout = Duration(seconds: 12);

  /// Cada cuánto se vuelve a mirar qué rutas tienen buses en vivo.
  static const Duration liveRoutesMaxAge = Duration(minutes: 10);

  /// Tiempo mínimo entre dos revisiones aunque el usuario refresque la lista.
  static const Duration liveRoutesMinGap = Duration(minutes: 1);

  // ── Reglas del mapa ────────────────────────────────────────────────

  /// Distancia del centro a la última consulta que ofrece «Buscar aquí».
  static const double searchHereDistanceMeters = 800;

  /// Distancia del usuario al centro del mapa a partir de la que se muestra.
  static const double farFromUserMeters = 500;

  /// A menos de esto el usuario ya está en el paradero (margen del GPS).
  static const double atStopMeters = 15;

  /// Hasta esta distancia se dibuja el camino a pie al paradero más cercano;
  /// más lejos solo se dice a cuánto está.
  static const double maxWalkToStopMeters = 2000;

  // ── Búsqueda de lugares ────────────────────────────────────────────

  static const int placeSearchMinChars = 3;
  static const Duration placeSearchDebounce = Duration(milliseconds: 400);
  static const Duration reverseGeocodeDebounce = Duration(milliseconds: 500);

  /// La dirección solo se pide si el pin se movió más que esto.
  static const double reverseGeocodeMinMoveMeters = 20;
}
