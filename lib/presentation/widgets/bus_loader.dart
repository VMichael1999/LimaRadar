import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Pantalla de carga: un bus (el de la empresa elegida o el rojo de la marca)
/// avanza con suspensión suave sobre una vía que traza la polilínea
/// celeste/roja, con paraderos y ondas de señal GPS en vivo.
///
/// Respeta `MediaQuery.maybeDisableAnimationsOf` (queda fijo sin movimiento) y
/// anuncia su estado una sola vez a lectores de pantalla (`liveRegion: true`).
class BusLoader extends StatefulWidget {
  const BusLoader({
    super.key,
    this.title = 'Cargando recorrido…',
    this.subtitle = 'Trazando ruta y paraderos',
    this.bus,
    this.semanticsLabel,
  });

  static const double busWidth = 84;
  static const double busHeight = 84;

  final String title;
  final String subtitle;

  /// Bus que avanza; sin él, el rojo de la marca.
  final Widget? bus;
  final String? semanticsLabel;

  @override
  State<BusLoader> createState() => _BusLoaderState();
}

class _BusLoaderState extends State<BusLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_reduceMotion) {
      _controller.stop();
      _controller.value = 0.52;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final dark = context.isDark;
    final label =
        widget.semanticsLabel ?? '${widget.title}. ${widget.subtitle}';

    return Semantics(
      container: true,
      liveRegion: true,
      label: label,
      child: ExcludeSemantics(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 252),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.surface.withValues(alpha: dark ? 0.96 : 0.97),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: palette.divider, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: palette.shadow,
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, busImage) {
                  final t = _controller.value;
                  final twoPi = math.pi * 2;
                  // Suspensión suave (2 oscilaciones por ciclo) + ligero vaivén longitudinal.
                  final bobY = _reduceMotion
                      ? 0.0
                      : math.sin(t * twoPi * 2) * 2.2;
                  final swayX = _reduceMotion ? 0.0 : math.sin(t * twoPi) * 3.2;
                  final pitch = _reduceMotion
                      ? 0.0
                      : math.cos(t * twoPi * 2) * 0.016;

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 196,
                        height: 90,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _BusStagePainter(
                                  progress: t,
                                  bobOffset: bobY,
                                  trackColor: palette.surface2,
                                  dashColor: palette.outline,
                                  dark: dark,
                                ),
                              ),
                            ),
                            Positioned(
                              top: 6,
                              child: Transform.translate(
                                offset: Offset(swayX, bobY),
                                child: Transform.rotate(
                                  angle: pitch,
                                  child: busImage,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: AppColors.live,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.live.withValues(
                                    alpha: _reduceMotion
                                        ? 0.4
                                        : 0.25 +
                                              0.45 *
                                                  (0.5 +
                                                      0.5 *
                                                          math.sin(
                                                            t * twoPi * 2,
                                                          )),
                                  ),
                                  blurRadius: 6,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: palette.ink,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        widget.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: palette.ink3,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  );
                },
                child:
                    widget.bus ??
                    Image.asset(
                      'assets/brand/loader_bus_3d.png',
                      width: BusLoader.busWidth,
                      height: BusLoader.busHeight,
                      fit: BoxFit.contain,
                      excludeFromSemantics: true,
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BusStagePainter extends CustomPainter {
  const _BusStagePainter({
    required this.progress,
    required this.bobOffset,
    required this.trackColor,
    required this.dashColor,
    required this.dark,
  });

  final double progress;
  final double bobOffset;
  final Color trackColor;
  final Color dashColor;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.5;
    final roadY = size.height - 13.0;
    const roadLeft = 10.0;
    final roadRight = size.width - 10.0;
    final roadWidth = roadRight - roadLeft;

    // 1. Ondas de radar GPS en vivo saliendo del techo del bus.
    final radarCenter = Offset(cx + 12, 20 + bobOffset * 0.5);
    for (var i = 0; i < 2; i++) {
      final p = (progress * 2 + i * 0.5) % 1.0;
      final radius = 10.0 + p * 20.0;
      final alpha = (1.0 - p) * (dark ? 0.55 : 0.45);
      final arcPaint = Paint()
        ..color = AppColors.live.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: radarCenter, radius: radius),
        -math.pi * 0.78,
        math.pi * 0.56,
        false,
        arcPaint,
      );
    }

    // 2. Carril base de la avenida.
    final trackRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, roadY), width: roadWidth, height: 8),
      const Radius.circular(99),
    );
    canvas.drawRRect(trackRect, Paint()..color = trackColor);

    // 3. Guiones de asfalto desplazándose de derecha a izquierda bajo las ruedas.
    canvas.save();
    canvas.clipRRect(trackRect);
    final dashPaint = Paint()
      ..color = dashColor
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    const step = 22.0;
    final offset = (progress * step * 3) % step;
    for (var x = roadLeft - step; x < roadRight + step; x += step) {
      final dx = x - offset;
      canvas.drawLine(Offset(dx, roadY), Offset(dx + 9, roadY), dashPaint);
    }

    // 4. Polilínea activa (degradado Lado A celeste -> Lado B rojo marca) avanzando.
    final head = (progress * 1.35).clamp(0.15, 1.0);
    final tail = ((progress - 0.38) * 1.35).clamp(0.0, 0.85);
    final segLeft = roadLeft + roadWidth * tail;
    final segRight = roadLeft + roadWidth * head;
    if (segRight > segLeft) {
      final routeRect = Rect.fromLTRB(segLeft, roadY - 3, segRight, roadY + 3);
      final routePaint = Paint()
        ..shader =
            const LinearGradient(
              colors: [AppColors.sideA, AppColors.accent],
            ).createShader(
              Rect.fromLTRB(roadLeft, roadY - 3, roadRight, roadY + 3),
            );
      canvas.drawRRect(
        RRect.fromRectAndRadius(routeRect, const Radius.circular(99)),
        routePaint,
      );
    }
    canvas.restore();

    // 5. Dos nodos de paradero pasando por la vía (celeste Lado A y rojo Lado B).
    for (var i = 0; i < 2; i++) {
      final u = 1.0 - ((progress + i * 0.5) % 1.0);
      final px = roadLeft + 10 + (roadWidth - 20) * u;
      final edgeFade = math.sin(u * math.pi).clamp(0.0, 1.0);
      final stopColor = i == 0 ? AppColors.sideA : AppColors.accent;
      canvas.drawCircle(
        Offset(px, roadY),
        5.0,
        Paint()..color = Colors.white.withValues(alpha: 0.95 * edgeFade),
      );
      canvas.drawCircle(
        Offset(px, roadY),
        3.1,
        Paint()..color = stopColor.withValues(alpha: edgeFade),
      );
    }

    // 6. Sombra dinámica bajo los neumáticos del bus sincronizada con la suspensión.
    final shadowScale = 1.0 - (bobOffset / 18.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, roadY - 3),
        width: 72 * shadowScale,
        height: 5.5 * shadowScale,
      ),
      Paint()
        ..color = Colors.black.withValues(alpha: dark ? 0.36 : 0.16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
  }

  @override
  bool shouldRepaint(_BusStagePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.bobOffset != bobOffset ||
      oldDelegate.dark != dark;
}

/// Indicador compacto propio para píldoras en vivo («Buscando buses…»):
/// reemplaza el mini `CircularProgressIndicator` con un radar giratorio + pulso.
class RadarSpinner extends StatefulWidget {
  const RadarSpinner({
    super.key,
    this.size = 15,
    this.color = AppColors.accent,
  });

  final double size;
  final Color color;

  @override
  State<RadarSpinner> createState() => _RadarSpinnerState();
}

class _RadarSpinnerState extends State<RadarSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
  );
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_reduceMotion) {
      _controller.stop();
      _controller.value = 0.25;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _RadarSpinnerPainter(
            progress: _controller.value,
            color: widget.color,
          ),
        ),
      ),
    );
  }
}

class _RadarSpinnerPainter extends CustomPainter {
  const _RadarSpinnerPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - 2.2) * 0.5;

    // Anillo guía tenue.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color.withValues(alpha: 0.20)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Arco de barrido de radar.
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      progress * math.pi * 2 - math.pi * 0.5,
      math.pi * 1.25,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.1
        ..strokeCap = StrokeCap.round,
    );

    // Punto central vivo.
    canvas.drawCircle(center, radius * 0.34, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_RadarSpinnerPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
