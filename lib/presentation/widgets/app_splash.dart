import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Splash animado de arranque en frío.
///
/// Empalma sin corte con el splash nativo (`#E11D48` + símbolo 3D centrado de
/// `144 dp` en Android/iOS), despliega una coreografía a 60 FPS (red urbana,
/// ruta en `'S'` trazándose en vivo, ondas de radar GPS, nombre de la app y
/// barra de recorrido) mientras [child] (`HomeShell`) ya inicializa el mapa
/// debajo, y se desmonta por completo al terminar para no consumir recursos.
class AppSplashGate extends StatefulWidget {
  const AppSplashGate({
    super.key,
    required this.child,
    this.enabled = true,
    this.duration = const Duration(milliseconds: 1850),
  });

  final Widget child;
  final bool enabled;
  final Duration duration;

  @override
  State<AppSplashGate> createState() => _AppSplashGateState();
}

class _AppSplashGateState extends State<AppSplashGate>
    with SingleTickerProviderStateMixin {
  static const String _symbolAsset = 'assets/brand/logo_symbol_transparent.png';

  late final AnimationController _controller =
      AnimationController(vsync: this, duration: widget.duration)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            setState(() => _completed = true);
          }
        });

  bool _completed = false;
  bool _started = false;
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.enabled) {
      _completed = true;
      return;
    }
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!_started) {
      _started = true;
      if (_reduceMotion) {
        _controller.duration = const Duration(milliseconds: 420);
      }
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_completed || !widget.enabled) return widget.child;

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        AnimatedBuilder(
          animation: _controller,
          builder: (context, symbol) {
            final t = _controller.value;
            final exitT = const Interval(
              0.76,
              1.0,
              curve: Curves.easeInOutCubic,
            ).transform(t);
            final opacity = (1.0 - exitT).clamp(0.0, 1.0);
            final exitScale = _reduceMotion ? 1.0 : 1.0 + 0.055 * exitT;

            // Desplaza suavemente el símbolo 3D hacia arriba para dar espacio
            // al título sin romper la continuidad con el centro del splash nativo.
            final liftT = const Interval(
              0.08,
              0.46,
              curve: Curves.easeOutCubic,
            ).transform(t);
            final liftY = _reduceMotion ? -24.0 : -28.0 * liftT;
            final floatY = _reduceMotion
                ? 0.0
                : math.sin(t * math.pi * 3) * 3.0 * liftT;

            final titleIn = const Interval(
              0.16,
              0.52,
              curve: Curves.easeOutCubic,
            ).transform(t);
            final pillIn = const Interval(
              0.26,
              0.60,
              curve: Curves.easeOutCubic,
            ).transform(t);
            final barProgress = const Interval(
              0.06,
              0.82,
              curve: Curves.easeInOutCubic,
            ).transform(t);

            return IgnorePointer(
              ignoring: exitT > 0.05,
              child: Opacity(
                opacity: opacity,
                child: AnnotatedRegion<SystemUiOverlayStyle>(
                  value: SystemUiOverlayStyle.light,
                  child: Transform.scale(
                    scale: exitScale,
                    child: Material(
                      type: MaterialType.transparency,
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          gradient: RadialGradient(
                            center: Alignment(-0.35, -0.45),
                            radius: 1.35,
                            colors: [
                              Color(0xFFFB456C),
                              AppColors.accent,
                              Color(0xFF881337),
                            ],
                            stops: [0.0, 0.48, 1.0],
                          ),
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (!_reduceMotion)
                              CustomPaint(
                                painter: _SplashTransitBackdropPainter(
                                  progress: t,
                                ),
                              ),
                            SafeArea(
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  // Símbolo 3D principal (arranca en el centro exacto de 144 dp).
                                  Transform.translate(
                                    offset: Offset(0, liftY + floatY),
                                    child: SizedBox(
                                      width: 152,
                                      height: 152,
                                      child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          Container(
                                            width: 132,
                                            height: 132,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              boxShadow: [
                                                BoxShadow(
                                                  color: const Color(
                                                    0xFF4C0519,
                                                  ).withValues(alpha: 0.36),
                                                  blurRadius: 34,
                                                  offset: const Offset(0, 16),
                                                ),
                                              ],
                                            ),
                                          ),
                                          symbol!,
                                        ],
                                      ),
                                    ),
                                  ),
                                  // Nombre de la app + cápsula «EN TIEMPO REAL» debajo del símbolo.
                                  Transform.translate(
                                    offset: Offset(
                                      0,
                                      96 + (1.0 - titleIn) * 14,
                                    ),
                                    child: Opacity(
                                      opacity: _reduceMotion ? 1.0 : titleIn,
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Text(
                                            'LimaRadar',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 34,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: -0.9,
                                              height: 1.05,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          Opacity(
                                            opacity: _reduceMotion
                                                ? 1.0
                                                : pillIn,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 14,
                                                    vertical: 6,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: Colors.white.withValues(
                                                  alpha: 0.14,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                border: Border.all(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.26),
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Container(
                                                    width: 8,
                                                    height: 8,
                                                    decoration:
                                                        const BoxDecoration(
                                                          color: AppColors.live,
                                                          shape:
                                                              BoxShape.circle,
                                                        ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  const Flexible(
                                                    child: Text(
                                                      'BUSES Y RUTAS EN TIEMPO REAL',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        letterSpacing: 1.0,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  // Barra inferior estilizada de recorrido origen -> destino.
                                  Positioned(
                                    bottom: 36,
                                    child: Opacity(
                                      opacity: _reduceMotion ? 1.0 : pillIn,
                                      child: _SplashRouteProgressBar(
                                        progress: barProgress,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
          child: Image.asset(
            _symbolAsset,
            width: 144,
            height: 144,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          ),
        ),
      ],
    );
  }
}

class _SplashRouteProgressBar extends StatelessWidget {
  const _SplashRouteProgressBar({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    const trackWidth = 156.0;
    return SizedBox(
      width: trackWidth,
      height: 18,
      child: CustomPaint(painter: _RouteProgressPainter(progress: progress)),
    );
  }
}

class _RouteProgressPainter extends CustomPainter {
  const _RouteProgressPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height * 0.5;
    const left = 8.0;
    final right = size.width - 8.0;
    final span = right - left;

    // Pista traslúcida.
    canvas.drawLine(
      Offset(left, cy),
      Offset(right, cy),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.24)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );

    // Tramo recorrido en porcelana cálida.
    final headX = left + span * progress.clamp(0.0, 1.0);
    canvas.drawLine(
      Offset(left, cy),
      Offset(headX, cy),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );

    // Nodo de salida ámbar y nodo de llegada esmeralda.
    canvas.drawCircle(Offset(left, cy), 4.5, Paint()..color = AppColors.amber);
    canvas.drawCircle(
      Offset(right, cy),
      4.5,
      Paint()
        ..color = progress > 0.92
            ? AppColors.live
            : Colors.white.withValues(alpha: 0.35),
    );

    // Pulso viajero en la punta del recorrido.
    canvas.drawCircle(
      Offset(headX, cy),
      6.5,
      Paint()..color = Colors.white.withValues(alpha: 0.32),
    );
    canvas.drawCircle(Offset(headX, cy), 3.8, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_RouteProgressPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _SplashTransitBackdropPainter extends CustomPainter {
  const _SplashTransitBackdropPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5 - 20);

    // 1. Cuadrícula cartográfica sutil en porcelana traslúcida.
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.055)
      ..strokeWidth = 1.0;
    const step = 56.0;
    for (var x = (size.width % step) * 0.5; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var y = (size.height % step) * 0.5; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // 2. Dos anillos concéntricos de radar GPS expandiéndose detrás del emblema.
    for (var i = 0; i < 2; i++) {
      final p = ((progress * 1.35) + i * 0.45) % 1.0;
      final r = 64.0 + p * 170.0;
      final alpha = (1.0 - p) * 0.18;
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..color = Colors.white.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    }

    // 3. Trazado vivo en 'S' que recorre diagonalmente el mapa de fondo.
    final routeDraw = const Interval(
      0.04,
      0.72,
      curve: Curves.easeInOutCubic,
    ).transform(progress);
    if (routeDraw <= 0) return;

    final p0 = Offset(size.width * 0.10, size.height * 0.74);
    final p1 = Offset(size.width * 0.78, size.height * 0.76);
    final p2 = Offset(size.width * 0.22, size.height * 0.22);
    final p3 = Offset(size.width * 0.90, size.height * 0.24);

    final path = Path()
      ..moveTo(p0.dx, p0.dy)
      ..cubicTo(p1.dx, p1.dy, p2.dx, p2.dy, p3.dx, p3.dy);

    // Pista base tenue.
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.08)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );

    for (final metric in path.computeMetrics()) {
      final len = metric.length * routeDraw;
      final active = metric.extractPath(0, len);
      canvas.drawPath(
        active,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.20)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round,
      );
      final tangent = metric.getTangentForOffset(len);
      if (tangent != null) {
        canvas.drawCircle(
          tangent.position,
          8,
          Paint()..color = AppColors.live.withValues(alpha: 0.35),
        );
        canvas.drawCircle(
          tangent.position,
          4.2,
          Paint()..color = Colors.white.withValues(alpha: 0.85),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_SplashTransitBackdropPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
