import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Tarjeta de ruta: bus de costado, nombre, código en su
/// etiqueta, empresa, una tercera línea y la estrella de favorita.
class RouteCard extends StatelessWidget {
  const RouteCard({
    super.key,
    required this.leading,
    required this.title,
    required this.company,
    required this.detail,
    required this.onTap,
    this.tag,
    this.favorite = false,
    this.onToggleFavorite,
  });

  final Widget leading;
  final String title;

  /// Código junto al nombre, si es distinto.
  final String? tag;
  final String company;

  /// Tercera línea.
  final Widget detail;
  final VoidCallback onTap;
  final bool favorite;
  final VoidCallback? onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final tag = this.tag;
    final onToggleFavorite = this.onToggleFavorite;
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          // A la derecha la estrella trae su propio margen (área de 48).
          padding: EdgeInsets.fromLTRB(
            12,
            12,
            onToggleFavorite == null ? 12 : 4,
            12,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.divider),
          ),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              height: 1.1,
                            ),
                          ),
                        ),
                        if (tag != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: palette.background,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: palette.divider),
                            ),
                            child: Text(
                              tag,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: palette.ink2,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      company,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: palette.ink2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    detail,
                  ],
                ),
              ),
              if (onToggleFavorite != null) ...[
                const SizedBox(width: 4),
                FavoriteStar(favorite: favorite, onTap: onToggleFavorite),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Tercera línea de [RouteCard] cuando es solo texto («Origen → destino»),
/// con la señal «En vivo» si la ruta tiene buses transmitiendo.
class RouteCardText extends StatelessWidget {
  const RouteCardText(this.text, {super.key, this.live = false});

  final String text;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 13, color: context.palette.ink3),
    );
    if (!live) return label;
    return Row(
      children: [
        Flexible(child: label),
        const SizedBox(width: 10),
        const LiveTag(),
      ],
    );
  }
}

/// Señal «En vivo» de una ruta con buses transmitiendo.
class LiveTag extends StatelessWidget {
  const LiveTag({super.key});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.sensors_rounded, size: 16, color: AppColors.live),
      const SizedBox(width: 4),
      Text(
        'En vivo',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: context.palette.ink2,
        ),
      ),
    ],
  );
}

/// Estrella para marcar una ruta: a color si es favorita, gris
/// tenue si no. Área táctil de 48.
class FavoriteStar extends StatelessWidget {
  const FavoriteStar({super.key, required this.favorite, required this.onTap});

  final bool favorite;
  final VoidCallback onTap;

  static const _grayscale = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      'assets/map/favorita.png',
      width: 40,
      height: 40,
      excludeFromSemantics: true,
    );
    return Semantics(
      button: true,
      enabled: true,
      toggled: favorite,
      label: favorite ? 'Quitar de favoritas' : 'Agregar a favoritas',
      // Nodo propio: si no, se funde con la tarjeta y no se puede activar.
      container: true,
      onTap: onTap,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 26,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              transitionBuilder: (child, animation) =>
                  ScaleTransition(scale: animation, child: child),
              child: favorite
                  ? KeyedSubtree(key: const ValueKey(true), child: image)
                  : Opacity(
                      key: const ValueKey(false),
                      opacity: context.isDark ? 0.45 : 0.35,
                      child: ColorFiltered(
                        colorFilter: _grayscale,
                        child: image,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
