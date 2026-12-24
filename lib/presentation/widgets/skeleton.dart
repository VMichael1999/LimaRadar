import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Color base de las formas grises del skeleton.

/// Skeleton de una carga: agrupa las formas grises
/// y lleva el reloj del brillo que pasa de izquierda a derecha cada 1,4 s.
///
/// Los lectores de pantalla oyen [label] una vez (región viva) y no las
/// formas grises. Con «reducir movimiento» el brillo se detiene.
class SkeletonGroup extends StatefulWidget {
  const SkeletonGroup({super.key, this.label, required this.child});

  /// Lo que se anuncia, por ejemplo «Cargando rutas». Sin etiqueta no se
  /// anuncia nada (cuando otro texto ya lo dice).
  final String? label;
  final Widget child;

  @override
  State<SkeletonGroup> createState() => _SkeletonGroupState();
}

class _SkeletonGroupState extends State<SkeletonGroup>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_reduceMotion) {
      _controller.stop();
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
    final content = ExcludeSemantics(
      child: _SkeletonScope(
        animation: _reduceMotion ? null : _controller,
        child: widget.child,
      ),
    );
    final label = widget.label;
    if (label == null) return content;
    return Semantics(
      container: true,
      liveRegion: true,
      label: label,
      child: content,
    );
  }
}

class _SkeletonScope extends InheritedWidget {
  const _SkeletonScope({required this.animation, required super.child});

  final Animation<double>? animation;

  @override
  bool updateShouldNotify(_SkeletonScope oldWidget) =>
      animation != oldWidget.animation;
}

/// Pasa el brillo sobre las formas grises de [child]. Envuelve solo formas
/// grises (no fondos blancos): el brillo se pinta donde hay algo dibujado.
class SkeletonShine extends StatelessWidget {
  const SkeletonShine({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final animation = context
        .dependOnInheritedWidgetOfExactType<_SkeletonScope>()
        ?.animation;
    if (animation == null) return child;
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        // La banda clara entra por la izquierda y sale por la derecha.
        final shift = animation.value * 4 - 2;
        final palette = context.palette;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            colors: [
              palette.skeletonBase,
              palette.skeletonShine,
              palette.skeletonBase,
            ],
            begin: Alignment(-1 + shift, 0),
            end: Alignment(1 + shift, 0),
          ).createShader(bounds),
          child: child,
        );
      },
    );
  }
}

/// Una forma gris. Va dentro de un [SkeletonShine].
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = 12,
    this.radius,
    this.widthFactor,
  });

  final double? width;
  final double height;
  final double? radius;

  /// Ancho como fracción del espacio disponible (0..1).
  final double? widthFactor;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.palette.skeletonBase,
        borderRadius: BorderRadius.circular(radius ?? height / 2),
      ),
    );
    if (widthFactor == null) return box;
    return FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: widthFactor,
      child: box,
    );
  }
}

/// Tarjeta blanca con una forma a la izquierda y dos líneas: la usan la
/// lista de rutas y los resultados de búsqueda.
class SkeletonRowCard extends StatelessWidget {
  const SkeletonRowCard({
    super.key,
    required this.leadingSize,
    required this.leadingRadius,
    required this.first,
    required this.second,
    this.radius = 12,
    this.padding = const EdgeInsets.all(12),
    this.border = true,
  });

  final double leadingSize;
  final double leadingRadius;
  final double first;
  final double second;
  final double radius;
  final EdgeInsets padding;
  final bool border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(radius),
        border: border ? Border.all(color: context.palette.divider) : null,
      ),
      child: SkeletonShine(
        child: Row(
          children: [
            SkeletonBox(
              width: leadingSize,
              height: leadingSize,
              radius: leadingRadius,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(widthFactor: first, height: 14),
                  const SizedBox(height: 9),
                  SkeletonBox(widthFactor: second, height: 11),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Anchos variados para que las filas no se vean todas iguales.
const skeletonWidths = [
  (0.74, 0.52),
  (0.62, 0.70),
  (0.80, 0.44),
  (0.58, 0.64),
  (0.70, 0.50),
  (0.66, 0.58),
];
