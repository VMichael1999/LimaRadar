import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../theme/app_theme.dart';
import 'bus_livery.dart';
import 'bus_avatar.dart';

/// Íconos de los marcadores, armados en tiempo de ejecución con los PNG de
/// `assets/`.
///
/// El bus se pinta por capas con los colores de su empresa ([BusLivery]),
/// visto desde arriba, a 10 × 20 px. Gira con el rumbo y lleva el código de
/// ruta en una etiqueta negra debajo que no gira, así se lee siempre. El ícono
/// mide 56 × 44 px: el área de toque es mayor que la del pin por defecto.
class MapIcons extends ChangeNotifier {
  MapIcons(this.devicePixelRatio);

  final double devicePixelRatio;
  final Map<String, BitmapDescriptor> _cache = {};
  final Set<String> _pending = {};
  final Map<String, Future<ui.Image>> _images = {};
  bool _notifyScheduled = false;
  bool _disposed = false;

  static const double _busWidth = 56;
  static const double _busHeight = 44;
  static const double _busCenterY = 16;
  static const Offset busAnchor = Offset(0.5, _busCenterY / _busHeight);

  static const double _stopSize = 40;
  static const Offset stopAnchor = Offset(0.5, 0.5);

  /// Ícono del bus o `null` mientras se dibuja (se avisa con
  /// `notifyListeners`). El rumbo se redondea a 15°.
  BitmapDescriptor? bus(
    String code,
    double heading, {
    BusLivery livery = BusLivery.generic,
    bool selected = false,
  }) {
    final bucket = (((heading % 360) + 360) % 360 / 15).round() % 24;
    final label = code.length > 8 ? code.substring(0, 8) : code;
    return _get(
      'bus|${livery.cacheKey}|$label|$bucket|$selected',
      () => _drawBus(label, bucket * 15.0, livery, selected),
    );
  }

  /// Paradero: uno pequeño (una ruta trae decenas) o, si es el más cercano,
  /// uno grande con halo.
  BitmapDescriptor? stop(String? side, {bool highlighted = false}) {
    final letter = side == 'B' ? 'B' : 'A';
    return _get(
      'stop|$letter|$highlighted',
      () => _drawStop(letter, highlighted),
    );
  }

  static const double _tripSize = 36;
  static const Offset tripAnchor = Offset(0.5, 0.5);

  /// Inicio del viaje: baliza verde.
  BitmapDescriptor? tripOrigin() => _get(
    'trip|origin',
    () => _drawAsset('assets/map/origen.png', _beaconSize),
  );

  /// Donde se baja: «Bajar aquí».
  BitmapDescriptor? tripStop() => _get(
    'trip|stop',
    () => _drawAsset('assets/map/bajar_aqui.png', _tripSize),
  );

  static const double _beaconSize = 48;

  /// El centro del anillo en el suelo de las balizas (x 128, y 222 de 256)
  /// toca el punto.
  static const Offset beaconAnchor = Offset(0.5, 0.87);

  static const double _bubbleHeight = 44;

  /// La colita de la burbuja apunta al tramo a pie.
  static const Offset bubbleAnchor = Offset(0.5, 1);

  /// Destino: baliza roja con bandera.
  BitmapDescriptor? tripDestination() => _get(
    'trip|destination',
    () => _drawAsset('assets/map/destino.png', _beaconSize),
  );

  /// Donde se sube: botón de bus.
  BitmapDescriptor? tripBoard() => _get(
    'trip|board',
    () => _drawAsset('assets/map/subir_bus.png', _tripSize),
  );

  /// Puntito del tramo a pie: círculo pizarra con borde blanco, visible
  /// en el mapa claro y en el oscuro.
  BitmapDescriptor? walkDot() => _get('trip|walkdot', _drawWalkDot);

  /// Ubicación del usuario: punto azul con borde blanco y halo.
  BitmapDescriptor? user() => _get('user', _drawUser);

  static const Offset userAnchor = Offset(0.5, 0.5);
  static const double _userSize = 40;

  Future<ui.Image> _drawUser() {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(devicePixelRatio);
    const c = Offset(_userSize / 2, _userSize / 2);
    canvas
      ..drawCircle(
        c,
        _userSize / 2,
        Paint()..color = AppColors.user.withValues(alpha: 0.18),
      )
      ..drawCircle(c, 9, Paint()..color = Colors.white)
      ..drawCircle(c, 6.5, Paint()..color = AppColors.user);
    return recorder.endRecording().toImage(
      (_userSize * devicePixelRatio).ceil(),
      (_userSize * devicePixelRatio).ceil(),
    );
  }

  static const double _walkDotSize = 11;

  Future<ui.Image> _drawWalkDot() {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(devicePixelRatio);
    const c = Offset(_walkDotSize / 2, _walkDotSize / 2);
    canvas
      ..drawCircle(c, 5.5, Paint()..color = Colors.white)
      ..drawCircle(c, 3.8, Paint()..color = AppPalette.light.ink2);
    return recorder.endRecording().toImage(
      (_walkDotSize * devicePixelRatio).ceil(),
      (_walkDotSize * devicePixelRatio).ceil(),
    );
  }

  /// Burbuja blanca «peatón N min» sobre el tramo a pie más largo.
  BitmapDescriptor? walkBubble(int minutes) =>
      _get('trip|walk|$minutes', () => _drawWalkBubble('$minutes min'));

  Future<ui.Image?> _drawWalkBubble(String text) async {
    final walker = await _image('assets/map/caminata.png');
    if (_disposed) return null;
    final paragraph =
        (ui.ParagraphBuilder(
                ui.ParagraphStyle(fontSize: 15, fontWeight: FontWeight.w800),
              )
              ..pushStyle(ui.TextStyle(color: AppPalette.light.ink))
              ..addText(text))
            .build()
          ..layout(const ui.ParagraphConstraints(width: 200));
    const iconSize = 22.0;
    const padX = 8.0;
    const boxHeight = 34.0;
    final width = (padX * 2 + iconSize + 4 + paragraph.maxIntrinsicWidth)
        .ceilToDouble();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(devicePixelRatio);
    final box = RRect.fromRectAndRadius(
      Rect.fromLTWH(2, 2, width - 4, boxHeight - 4),
      const Radius.circular(8),
    );
    final tail = Path()
      ..moveTo(width / 2 - 7, boxHeight - 3)
      ..lineTo(width / 2, _bubbleHeight - 2)
      ..lineTo(width / 2 + 7, boxHeight - 3)
      ..close();
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.22)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
    canvas
      ..drawRRect(box.shift(const Offset(0, 1)), shadow)
      ..drawRRect(box, Paint()..color = Colors.white)
      ..drawPath(tail, Paint()..color = Colors.white);
    const cy = boxHeight / 2;
    _paintImage(
      canvas,
      walker,
      Rect.fromCenter(
        center: const Offset(padX + iconSize / 2, cy),
        width: iconSize,
        height: iconSize,
      ),
    );
    canvas.drawParagraph(
      paragraph,
      Offset(padX + iconSize + 4, cy - paragraph.height / 2),
    );
    return recorder.endRecording().toImage(
      (width * devicePixelRatio).ceil(),
      (_bubbleHeight * devicePixelRatio).ceil(),
    );
  }

  /// PNG de los assets, decodificado una sola vez.
  Future<ui.Image> _image(String asset) => _images.putIfAbsent(asset, () async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  });

  static void _paintImage(Canvas canvas, ui.Image image, Rect dst) {
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      dst,
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  /// Un PNG cuadrado de los assets a [size] × [size] px.
  Future<ui.Image?> _drawAsset(String asset, double size) async {
    final image = await _image(asset);
    if (_disposed) return null;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(devicePixelRatio);
    _paintImage(canvas, image, Rect.fromLTWH(0, 0, size, size));
    return recorder.endRecording().toImage(
      (size * devicePixelRatio).ceil(),
      (size * devicePixelRatio).ceil(),
    );
  }

  BitmapDescriptor? _get(String key, Future<ui.Image?> Function() draw) {
    final hit = _cache[key];
    if (hit != null) return hit;
    if (_pending.add(key)) {
      draw().then((image) async {
        if (image == null) return;
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        if (_disposed || data == null) return;
        _cache[key] = BitmapDescriptor.bytes(
          data.buffer.asUint8List(),
          imagePixelRatio: devicePixelRatio,
        );
        _pending.remove(key);
        _scheduleNotify();
      });
    }
    return null;
  }

  void _scheduleNotify() {
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    Future<void>.delayed(const Duration(milliseconds: 16), () {
      _notifyScheduled = false;
      if (!_disposed) notifyListeners();
    });
  }

  Future<ui.Image?> _drawBus(
    String label,
    double headingDeg,
    BusLivery livery,
    bool selected,
  ) async {
    final layers = await Future.wait([
      _image(BusLayerAssets.topUnderlay),
      _image(BusLayerAssets.topMask),
      _image(BusLayerAssets.topOverlay),
    ]);
    if (_disposed) return null;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(devicePixelRatio);
    const cx = _busWidth / 2;
    const cy = _busCenterY;

    if (selected) {
      canvas
        ..drawCircle(
          const Offset(cx, cy),
          15,
          Paint()..color = AppColors.accent.withValues(alpha: 0.16),
        )
        ..drawCircle(
          const Offset(cx, cy),
          14,
          Paint()
            ..color = AppColors.accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
    }

    canvas
      ..save()
      ..translate(cx, cy)
      ..rotate(headingDeg * math.pi / 180)
      ..scale(selected ? 1.15 : 1);
    paintTopBus(
      canvas,
      Rect.fromCenter(center: Offset.zero, width: 10, height: 20),
      livery,
      underlay: layers[0],
      mask: layers[1],
      overlay: layers[2],
    );
    canvas.restore();

    final paragraph =
        (ui.ParagraphBuilder(
                ui.ParagraphStyle(
                  textAlign: TextAlign.center,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  maxLines: 1,
                ),
              )
              ..pushStyle(ui.TextStyle(color: Colors.white))
              ..addText(label))
            .build()
          ..layout(const ui.ParagraphConstraints(width: _busWidth));
    const pillTop = 28.0;
    const pillHeight = 13.0;
    final pill = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: const Offset(cx, pillTop + pillHeight / 2),
        width: math.min(_busWidth - 2, paragraph.maxIntrinsicWidth + 7),
        height: pillHeight,
      ),
      const Radius.circular(4.5),
    );
    canvas
      ..drawRRect(pill, Paint()..color = AppPalette.light.ink)
      ..drawParagraph(
        paragraph,
        Offset(0, pillTop + (pillHeight - paragraph.height) / 2),
      );

    return recorder.endRecording().toImage(
      (_busWidth * devicePixelRatio).ceil(),
      (_busHeight * devicePixelRatio).ceil(),
    );
  }

  /// Paradero: celeste para la ida y rojo para
  /// la vuelta, como sus polilíneas. El más cercano va más grande y con un
  /// halo del color del sentido.
  Future<ui.Image?> _drawStop(String letter, bool highlighted) async {
    final image = await _image(
      letter == 'B'
          ? 'assets/map/paradero_rojo.png'
          : 'assets/map/paradero_celeste.png',
    );
    if (_disposed) return null;
    final size = highlighted ? _stopSize : 18.0;
    final c = Offset(size / 2, size / 2);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(devicePixelRatio);
    if (highlighted) {
      canvas.drawCircle(
        c,
        19,
        Paint()..color = AppColors.side(letter).withValues(alpha: 0.22),
      );
    }
    final inner = highlighted ? 30.0 : 18.0;
    _paintImage(
      canvas,
      image,
      Rect.fromCenter(center: c, width: inner, height: inner),
    );
    return recorder.endRecording().toImage(
      (size * devicePixelRatio).ceil(),
      (size * devicePixelRatio).ceil(),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    for (final image in _images.values) {
      image.then((i) => i.dispose(), onError: (_) {});
    }
    super.dispose();
  }
}
