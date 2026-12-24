import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../core/geo/geo_utils.dart';

/// Animación «serpiente» de una polilínea: devuelve el tramo recorrido
/// hasta [fraction] (0..1) de la longitud total, interpolando el último
/// punto para que avance suave.
class PolylineAnimator {
  PolylineAnimator(this.points) : _cumulative = _cumulativeDistances(points);

  final List<LatLng> points;
  final List<double> _cumulative;

  double get totalMeters => _cumulative.isEmpty ? 0 : _cumulative.last;

  List<LatLng> prefix(double fraction) {
    if (points.length < 2) return List.of(points);
    final f = fraction.clamp(0.0, 1.0);
    if (f >= 1) return List.of(points);
    final target = totalMeters * f;
    final result = <LatLng>[points.first];
    for (var i = 1; i < points.length; i++) {
      if (_cumulative[i] <= target) {
        result.add(points[i]);
        continue;
      }
      final segment = _cumulative[i] - _cumulative[i - 1];
      final t = segment <= 0 ? 0.0 : (target - _cumulative[i - 1]) / segment;
      result.add(interpolateLatLng(points[i - 1], points[i], t));
      break;
    }
    return result;
  }

  static List<double> _cumulativeDistances(List<LatLng> points) {
    if (points.isEmpty) return const [];
    final result = <double>[0];
    for (var i = 1; i < points.length; i++) {
      result.add(result.last + distanceMeters(points[i - 1], points[i]));
    }
    return result;
  }
}

/// Repite la animación «serpiente»: cuando termina, deja la línea completa
/// [pause] y vuelve a empezar. Con «reducir movimiento» muestra la línea
/// completa y no anima.
class SnakeLoop {
  SnakeLoop(this.controller, {this.pause = const Duration(seconds: 3)}) {
    controller.addStatusListener(_onStatus);
  }

  final AnimationController controller;
  final Duration pause;
  Timer? _timer;
  bool _running = false;

  bool get isRunning => _running;

  /// Empieza desde cero (al cargar la ruta o al cambiar de sentido).
  void start({bool reduceMotion = false}) {
    _timer?.cancel();
    if (reduceMotion) {
      _running = false;
      controller.value = 1;
      return;
    }
    _running = true;
    controller.forward(from: 0);
  }

  void stop() {
    _running = false;
    _timer?.cancel();
  }

  void _onStatus(AnimationStatus status) {
    if (!_running || status != AnimationStatus.completed) return;
    _timer?.cancel();
    _timer = Timer(pause, () {
      if (_running) controller.forward(from: 0);
    });
  }

  void dispose() {
    stop();
    controller.removeStatusListener(_onStatus);
  }
}
