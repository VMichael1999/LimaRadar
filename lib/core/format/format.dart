/// Formatos visibles en español (Perú).
library;

/// `350 m`, `1,2 km`, `12 km`.
String formatDistance(double meters) {
  if (meters.isNaN || meters < 0) return '—';
  if (meters < 1000) return '${(meters / 10).round() * 10} m';
  final km = meters / 1000;
  if (km >= 10) return '${km.round()} km';
  return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
}

/// `32 km/h` o `—`.
String formatSpeed(double? kmh) =>
    kmh == null || kmh.isNaN ? '—' : '${kmh.round()} km/h';

/// Hora `HH:mm` de [time].
String formatClock(DateTime time) =>
    '${time.hour.toString().padLeft(2, '0')}:'
    '${time.minute.toString().padLeft(2, '0')}';
