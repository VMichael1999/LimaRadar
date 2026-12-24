import 'dart:async';
import 'dart:math' as math;

import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../core/geo/geo_utils.dart';

/// Estado interpolado de un bus para un frame.
class InterpolatedBus {
  const InterpolatedBus({
    required this.position,
    required this.rotation,
    required this.alpha,
  });

  final LatLng position;
  final double rotation;
  final double alpha;
}

class _BusSample {
  const _BusSample(this.timestamp, this.position);

  final DateTime timestamp;
  final LatLng position;
}

/// Suaviza el movimiento de los marcadores reproduciendo las muestras con
/// un retardo fijo entre dos puntos reales.
class BusInterpolationService {
  BusInterpolationService({this.renderDelay = defaultRenderDelay});

  static const Duration defaultRenderDelay = Duration(milliseconds: 4000);
  static const Duration frameInterval = Duration(milliseconds: 50);
  static const Duration bufferRetention = Duration(seconds: 60);
  static const Duration duplicateThreshold = Duration(milliseconds: 500);
  static const double headingMinDistanceMeters = 1.0;
  static const double alphaStep = 0.1;

  /// Retardo del dibujo; debe ser mayor que el tiempo entre muestras.
  final Duration renderDelay;

  void Function(Map<String, InterpolatedBus> markers) onMarkersReady = (_) {};

  final Map<String, List<_BusSample>> _buffers = {};
  final Map<String, double> _headings = {};
  final Map<String, double> _alphas = {};
  Timer? _timer;
  bool _emittedEmpty = false;

  Set<String> get activeIds => _buffers.keys.toSet();

  void start() {
    _timer ??= Timer.periodic(frameInterval, (_) => _tick());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  void updateMarkerPosition(String id, LatLng position) {
    final now = DateTime.now();
    final normalized = normalizeLatLng(position.latitude, position.longitude);
    final buffer = _buffers.putIfAbsent(id, () => []);
    if (buffer.isNotEmpty &&
        now.difference(buffer.last.timestamp) < duplicateThreshold) {
      return;
    }
    buffer.add(_BusSample(now, normalized));
    _prune(buffer, now);
    _alphas.putIfAbsent(id, () => 0.0);
  }

  /// Vacía todos los buffers (al ocultar los buses) y emite un frame vacío.
  void clear() {
    _buffers.clear();
    _headings.clear();
    _alphas.clear();
    _emittedEmpty = true;
    onMarkersReady(const {});
  }

  void removeMarker(String id) {
    _buffers.remove(id);
    _headings.remove(id);
    _alphas.remove(id);
  }

  void _prune(List<_BusSample> buffer, DateTime now) {
    final cutoff = now.subtract(bufferRetention);
    // Conserva siempre la muestra inmediatamente anterior al corte para
    // poder interpolar entre dos puntos reales.
    while (buffer.length > 2 && buffer[1].timestamp.isBefore(cutoff)) {
      buffer.removeAt(0);
    }
  }

  void _tick() {
    // Sin buses no hay nada que animar: no repintamos 20 veces por segundo.
    if (_buffers.isEmpty) {
      if (_emittedEmpty) return;
      _emittedEmpty = true;
      onMarkersReady(const {});
      return;
    }
    _emittedEmpty = false;
    final t = DateTime.now().subtract(renderDelay);
    final result = <String, InterpolatedBus>{};

    for (final entry in _buffers.entries) {
      final id = entry.key;
      final buffer = entry.value;
      if (buffer.isEmpty) continue;

      var position = buffer.first.position;
      var rotation = _headings[id] ?? 0.0;

      if (buffer.length > 1 && !t.isBefore(buffer.first.timestamp)) {
        if (!t.isBefore(buffer.last.timestamp)) {
          position = buffer.last.position;
        } else {
          var index = 0;
          while (index < buffer.length - 2 &&
              buffer[index + 1].timestamp.isBefore(t)) {
            index++;
          }
          final p1 = buffer[index];
          final p2 = buffer[index + 1];
          final span = p2.timestamp.difference(p1.timestamp).inMilliseconds;
          final elapsed = t.difference(p1.timestamp).inMilliseconds;
          final fraction = span <= 0 ? 1.0 : elapsed / span;
          position = interpolateLatLng(p1.position, p2.position, fraction);

          final distance = distanceMeters(p1.position, p2.position);
          if (distance > headingMinDistanceMeters) {
            final heading = headingDegrees(p1.position, p2.position);
            if (!heading.isNaN) {
              rotation = heading;
              _headings[id] = heading;
            }
          }
        }
      }

      final alpha = math.min(1.0, (_alphas[id] ?? 0.0) + alphaStep);
      _alphas[id] = alpha;
      result[id] = InterpolatedBus(
        position: position,
        rotation: rotation,
        alpha: alpha,
      );
    }

    onMarkersReady(result);
  }
}
