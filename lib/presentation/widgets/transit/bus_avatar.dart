import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'bus_livery.dart';

/// Las 6 capas del bus: sombra, máscara de la carrocería y volumen, de costado y
/// desde arriba.
abstract final class BusLayerAssets {
  static const sideUnderlay = 'assets/buses_layers/side_underlay.png';
  static const sideMask = 'assets/buses_layers/side_mask.png';
  static const sideOverlay = 'assets/buses_layers/side_overlay.png';

  static const topUnderlay = 'assets/buses_layers/top_underlay.png';
  static const topMask = 'assets/buses_layers/top_mask.png';
  static const topOverlay = 'assets/buses_layers/top_overlay.png';
}

/// Pinta el bus 3D visto de costado (`256 × 256` unidades lógicas) sobre
/// [canvas] dentro de [dst], aplicando [colors] entre la máscara y el overlay
/// volumétrico 3D (sombras, brillos, parabrisas celeste y ruedas).
void paintSideBus(
  Canvas canvas,
  Rect dst,
  BusLivery colors, {
  required ui.Image underlay,
  required ui.Image mask,
  required ui.Image overlay,
}) {
  const w = 256.0;
  const h = 256.0;
  const full = Rect.fromLTWH(0, 0, w, h);
  final filter = Paint()..filterQuality = FilterQuality.high;

  canvas
    ..save()
    ..translate(dst.left, dst.top)
    ..scale(dst.width / w, dst.height / h);

  void drawImg(ui.Image img, [Paint? p]) {
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      full,
      p ?? filter,
    );
  }

  // 1. Sombra de contacto suave y espejo retrovisor.
  drawImg(underlay);

  // 2. Pintura de carrocería y franjas recortada con la máscara alfa 3D.
  canvas.saveLayer(full, Paint());
  final bodies = colors.bodyColors;
  canvas.drawRect(full, Paint()..color = bodies.first);
  if (bodies.length == 2) {
    canvas.drawRect(
      const Rect.fromLTRB(0, 114, w, h),
      Paint()..color = bodies[1],
    );
  } else if (bodies.length >= 3) {
    canvas
      ..drawRect(
        const Rect.fromLTRB(0, 108, w, 142),
        Paint()..color = bodies[1],
      )
      ..drawRect(const Rect.fromLTRB(0, 142, w, h), Paint()..color = bodies[2]);
  }

  final stripes = colors.stripeColors;
  if (stripes.isNotEmpty) {
    final n = math.min(stripes.length, 4);
    const bandTop = 119.0;
    const bandBot = 151.0;
    const totalH = bandBot - bandTop;
    final sh = (totalH / n).clamp(5.0, 11.0);
    final startY = bandTop + (totalH - sh * n) / 2;
    for (var i = 0; i < n; i++) {
      final y0 = startY + i * sh;
      canvas.drawRect(
        Rect.fromLTWH(16, y0, 224, sh),
        Paint()..color = stripes[i],
      );
    }
  }

  drawImg(
    mask,
    Paint()
      ..blendMode = BlendMode.dstIn
      ..filterQuality = FilterQuality.high,
  );
  canvas.restore();

  // 3. Iluminación 3D, contorno, ventanas celestes, faros y neumáticos.
  drawImg(overlay);
  canvas.restore();
}

/// Pinta el marcador 3D visto desde arriba (`76 × 153` unidades, frente hacia
/// arriba) dentro de [dst], con los colores de [colors].
void paintTopBus(
  Canvas canvas,
  Rect dst,
  BusLivery colors, {
  required ui.Image underlay,
  required ui.Image mask,
  required ui.Image overlay,
}) {
  const w = 76.0;
  const h = 153.0;
  const full = Rect.fromLTWH(0, 0, w, h);
  final filter = Paint()..filterQuality = FilterQuality.high;

  canvas
    ..save()
    ..translate(dst.left, dst.top)
    ..scale(dst.width / w, dst.height / h);

  void drawImg(ui.Image img, [Paint? p]) {
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      full,
      p ?? filter,
    );
  }

  // 1. Sombra flotante y espejos retrovisores laterales.
  drawImg(underlay);

  // 2. Color de capó/techo y franjas longitudinales recortados por top_mask.
  canvas.saveLayer(full, Paint());
  final bodies = colors.bodyColors;
  canvas.drawRect(full, Paint()..color = bodies.first);
  if (bodies.length == 2) {
    canvas.drawRect(
      const Rect.fromLTRB(18, 32, w - 18, h - 8),
      Paint()..color = bodies[1],
    );
  } else if (bodies.length >= 3) {
    canvas
      ..drawRect(
        const Rect.fromLTRB(16, 32, w / 2, h - 8),
        Paint()..color = bodies[1],
      )
      ..drawRect(
        const Rect.fromLTRB(w / 2, 32, w - 16, h - 8),
        Paint()..color = bodies[2],
      );
  }

  final stripes = colors.stripeColors;
  if (stripes.isNotEmpty) {
    final n = math.min(stripes.length, 4);
    const bandL = 21.0;
    const bandR = 55.0;
    const totalW = bandR - bandL;
    final sw = (totalW / n).clamp(4.0, 10.0);
    final startX = bandL + (totalW - sw * n) / 2;
    for (var i = 0; i < n; i++) {
      final x0 = startX + i * sw;
      canvas.drawRect(
        Rect.fromLTWH(x0, 30, sw, 113),
        Paint()..color = stripes[i],
      );
    }
  }

  drawImg(
    mask,
    Paint()
      ..blendMode = BlendMode.dstIn
      ..filterQuality = FilterQuality.high,
  );
  canvas.restore();

  // 3. Domo 3D del techo, parabrisas curvo, faros delanteros y luces traseras.
  drawImg(overlay);
  canvas.restore();
}

/// Caché global en memoria de las 3 capas laterales para no decodificar el PNG
/// por cada fila de `ListView`.
class _SideLayersCache {
  static ({ui.Image underlay, ui.Image mask, ui.Image overlay})? value;
  static Future<({ui.Image underlay, ui.Image mask, ui.Image overlay})>?
  _loading;

  static Future<({ui.Image underlay, ui.Image mask, ui.Image overlay})> load() {
    if (value case final ready?) return SynchronousFuture(ready);
    return _loading ??= _decodeAll();
  }

  static Future<({ui.Image underlay, ui.Image mask, ui.Image overlay})>
  _decodeAll() async {
    Future<ui.Image> one(String asset) async {
      final data = await rootBundle.load(asset);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    }

    final results = await Future.wait([
      one(BusLayerAssets.sideUnderlay),
      one(BusLayerAssets.sideMask),
      one(BusLayerAssets.sideOverlay),
    ]);
    final bundle = (
      underlay: results[0],
      mask: results[1],
      overlay: results[2],
    );
    value = bundle;
    return bundle;
  }
}

/// Bus visto de costado, pintado con los colores de su empresa.
class SideBusAvatar extends StatefulWidget {
  const SideBusAvatar({
    super.key,
    required this.livery,
    this.width = 64,
    this.height = 64,
    this.fit = BoxFit.contain,
  });

  final BusLivery livery;
  final double width;
  final double height;
  final BoxFit fit;

  @override
  State<SideBusAvatar> createState() => _SideBusAvatarState();
}

class _SideBusAvatarState extends State<SideBusAvatar> {
  ({ui.Image underlay, ui.Image mask, ui.Image overlay})? _layers =
      _SideLayersCache.value;

  @override
  void initState() {
    super.initState();
    if (_layers == null) {
      _SideLayersCache.load().then((loaded) {
        if (mounted) setState(() => _layers = loaded);
      }, onError: (_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final layers = _layers;
    if (layers == null) {
      return SizedBox(width: widget.width, height: widget.height);
    }
    return ExcludeSemantics(
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: ClipRect(
          child: CustomPaint(
            painter: _SideBusPainter(
              colors: widget.livery,
              layers: layers,
              fit: widget.fit,
            ),
          ),
        ),
      ),
    );
  }
}

class _SideBusPainter extends CustomPainter {
  const _SideBusPainter({
    required this.colors,
    required this.layers,
    required this.fit,
  });

  final BusLivery colors;
  final ({ui.Image underlay, ui.Image mask, ui.Image overlay}) layers;
  final BoxFit fit;

  @override
  void paint(Canvas canvas, Size size) {
    final fitted = applyBoxFit(fit, const Size(256, 256), size);
    final dst = Alignment.center.inscribe(
      fitted.destination,
      Offset.zero & size,
    );
    paintSideBus(
      canvas,
      dst,
      colors,
      underlay: layers.underlay,
      mask: layers.mask,
      overlay: layers.overlay,
    );
  }

  @override
  bool shouldRepaint(_SideBusPainter oldDelegate) =>
      oldDelegate.colors != colors || oldDelegate.fit != fit;
}
