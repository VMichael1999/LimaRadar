import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Píldora blanca de información sobre el mapa (búsqueda, «12 en vivo»,
/// «Buscar en esta zona»). Junto con [MapRoundButton] son las dos únicas
/// familias de control del mapa.
class MapPill extends StatelessWidget {
  const MapPill({
    super.key,
    required this.child,
    this.onTap,
    this.color,
    this.height = 40,
    this.padding = const EdgeInsets.symmetric(horizontal: 14),
  });

  final Widget child;
  final VoidCallback? onTap;

  /// Fondo; por defecto la superficie del modo actual.
  final Color? color;
  final double height;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color ?? context.palette.surface,
      elevation: 3,
      shadowColor: Colors.black26,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      child: InkWell(
        customBorder: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: Padding(
            padding: padding,
            // widthFactor 1: la píldora mide lo que su contenido.
            child: Center(widthFactor: 1, child: child),
          ),
        ),
      ),
    );
  }
}

/// Botón redondo de 52 px con un ícono de Material: negro, rojo cuando está
/// activo o blanco ([light]). Queda para «Volver», que no tiene imagen
/// propia; el resto usa [MapAssetButton].
class MapRoundButton extends StatelessWidget {
  const MapRoundButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
    this.light = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool active;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final background = active
        ? AppColors.accent
        : light
        ? context.palette.surface
        : context.palette.inverse;
    return Tooltip(
      message: tooltip,
      // La etiqueta la da el Semantics de abajo; si no, VoiceOver la lee dos
      // veces («Mapa oscuroMapa oscuro»).
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        toggled: active,
        enabled: onPressed != null,
        onTap: onPressed,
        label: tooltip,
        excludeSemantics: true,
        child: Material(
          color: background,
          elevation: 4,
          shadowColor: Colors.black38,
          // Borde claro sutil: el botón negro se distingue en el mapa oscuro.
          shape: CircleBorder(
            side: light || active
                ? BorderSide.none
                : BorderSide(color: Colors.white.withValues(alpha: 0.18)),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: SizedBox(
              width: 52,
              height: 52,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: Icon(
                  icon,
                  key: ValueKey(icon),
                  color: light ? context.palette.ink : Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón flotante: el PNG ya trae el
/// aro de porcelana, el cojín (azul noche o rojo si está [active]) y su
/// sombra, así que se dibuja tal cual a 60 px (el disco visible mide ~51).
class MapAssetButton extends StatelessWidget {
  const MapAssetButton({
    super.key,
    required this.asset,
    required this.tooltip,
    required this.onPressed,
    this.active,
    this.size = defaultSize,
  });

  final String asset;
  final String tooltip;
  final VoidCallback? onPressed;

  /// Estado de un interruptor (tráfico, buses, modo oscuro); `null` si el
  /// botón es una acción.
  final bool? active;

  /// Tamaño del PNG; en el detalle de ruta se usa [compactSize].
  final double size;

  static const double defaultSize = 60;

  /// Detalle de ruta: cuatro botones apilados, un poco más chicos.
  static const double compactSize = 52;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        toggled: active,
        enabled: onPressed != null,
        onTap: onPressed,
        label: tooltip,
        excludeSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Opacity(
                key: ValueKey(asset),
                // Deshabilitado (p. ej. mientras carga la ruta): atenuado.
                opacity: onPressed == null ? 0.45 : 1,
                child: Image.asset(
                  asset,
                  width: size,
                  height: size,
                  filterQuality: FilterQuality.medium,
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

/// Etiqueta roja pequeña (p. ej. «1,2 km» sobre el botón de ubicación).
class MapTag extends StatelessWidget {
  const MapTag({super.key, required this.text, this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.accent,
      elevation: 3,
      shadowColor: Colors.black26,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      child: InkWell(
        customBorder: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

/// Globo oscuro de ayuda junto a un botón («Ver buses cerca de ti»).
class MapHintBubble extends StatelessWidget {
  const MapHintBubble({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: context.palette.inverse,
          borderRadius: BorderRadius.circular(8),
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8)],
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// Aviso de una línea sobre el mapa (conexión caída, sin buses…).
class MapNotice extends StatelessWidget {
  const MapNotice({
    super.key,
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
    this.warning = false,
  });

  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final fg = warning ? context.palette.warningText : context.palette.ink;
    return Material(
      color: warning ? context.palette.warningSoft : context.palette.surface,
      elevation: 3,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Row(
          children: [
            Icon(icon, size: 20, color: fg),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: TextStyle(color: fg, fontWeight: FontWeight.w600),
              ),
            ),
            if (actionLabel != null)
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(foregroundColor: fg),
                child: Text(
                  actionLabel!,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              )
            else
              const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}

/// Pin central para elegir un punto moviendo el mapa, con la tarjeta oscura
/// de la dirección encima.
class CenterPin extends StatelessWidget {
  const CenterPin({super.key, this.label});

  /// Dirección bajo el pin; `null` mientras se busca.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final text = label;
    return IgnorePointer(
      child: Center(
        // La punta del pin queda en el centro del mapa.
        child: FractionalTranslation(
          translation: const Offset(0, -0.5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                constraints: const BoxConstraints(maxWidth: 260),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: context.palette.inverse,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [
                    BoxShadow(color: Colors.black26, blurRadius: 10),
                  ],
                ),
                child: Text(
                  text ?? 'Buscando la dirección…',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: text == null ? Colors.white70 : Colors.white,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.accent.withValues(alpha: 0.35),
                      blurRadius: 0,
                      spreadRadius: 8,
                    ),
                  ],
                ),
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Container(width: 3, height: 12, color: context.palette.inverse),
            ],
          ),
        ),
      ),
    );
  }
}

/// Botón redondo de refrescar con el mismo disco 3D que [MapAssetButton]:
/// el ícono va encima del PNG vacío para poder girarlo. Da una vuelta en
/// cada toque y sigue girando mientras [loading].
class MapRefreshButton extends StatefulWidget {
  const MapRefreshButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
    this.loading = false,
    this.size = MapAssetButton.defaultSize,
  });

  final String tooltip;
  final VoidCallback onPressed;
  final bool loading;
  final double size;

  @override
  State<MapRefreshButton> createState() => _MapRefreshButtonState();
}

class _MapRefreshButtonState extends State<MapRefreshButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );

  @override
  void initState() {
    super.initState();
    if (widget.loading) _spin.repeat();
  }

  @override
  void didUpdateWidget(MapRefreshButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loading && !oldWidget.loading) {
      _spin.repeat();
    } else if (!widget.loading && oldWidget.loading) {
      // Termina la vuelta en curso en vez de cortarla a la mitad.
      _spin.forward();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  void _onTap() {
    if (!_spin.isAnimating) _spin.forward(from: 0);
    widget.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return Tooltip(
      message: widget.tooltip,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        onTap: _onTap,
        label: widget.tooltip,
        excludeSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: _onTap,
            child: SizedBox.square(
              dimension: size,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Image.asset(
                    'assets/map/fab_base.png',
                    width: size,
                    height: size,
                    filterQuality: FilterQuality.medium,
                    excludeFromSemantics: true,
                  ),
                  RotationTransition(
                    turns: _spin,
                    child: Icon(
                      Icons.refresh_rounded,
                      size: size * 0.46,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Columna de capas del mapa: modo oscuro de toda la app, tráfico y, con
/// un viaje abierto, refrescar sus buses (arriba a la derecha).
class MapLayerButtons extends StatelessWidget {
  const MapLayerButtons({
    super.key,
    required this.dark,
    required this.traffic,
    required this.onDark,
    required this.onTraffic,
    this.onRefreshBuses,
    this.refreshingBuses = false,
    this.size = MapAssetButton.defaultSize,
  });

  final double size;
  final bool dark;
  final bool traffic;
  final VoidCallback onDark;
  final VoidCallback onTraffic;

  /// `null` oculta el botón de refrescar.
  final VoidCallback? onRefreshBuses;
  final bool refreshingBuses;

  @override
  Widget build(BuildContext context) {
    final gap = SizedBox(height: size < MapAssetButton.defaultSize ? 6 : 8);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Luna en modo claro; sol rojo para volver a claro.
        MapAssetButton(
          asset: dark ? 'assets/map/fab_sol.png' : 'assets/map/fab_luna.png',
          tooltip: dark ? 'Modo claro' : 'Modo oscuro',
          active: dark,
          onPressed: onDark,
          size: size,
        ),
        gap,
        // Semáforo apagado o encendido en rojo.
        MapAssetButton(
          asset: traffic
              ? 'assets/map/fab_trafico_on.png'
              : 'assets/map/fab_trafico.png',
          tooltip: traffic ? 'Ocultar tráfico' : 'Ver tráfico',
          active: traffic,
          onPressed: onTraffic,
          size: size,
        ),
        if (onRefreshBuses != null) ...[
          gap,
          MapRefreshButton(
            tooltip: 'Actualizar buses del viaje',
            onPressed: onRefreshBuses!,
            loading: refreshingBuses,
            size: size,
          ),
        ],
      ],
    );
  }
}
