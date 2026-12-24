import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/format/format.dart';
import '../../theme/app_theme.dart';

/// Ficha de un bus en vivo: la ruta como etiqueta, la empresa, un panel con el
/// bus y su placa, y los datos en una sola línea. Cada dato aparece una vez.
///
/// Es hoja inferior en el mapa y tarjeta flotante ([floating]) en el detalle
/// de ruta y en el diálogo del viaje.
class BusCard extends StatelessWidget {
  const BusCard({
    super.key,
    required this.title,
    required this.avatar,
    required this.name,
    required this.onClose,
    this.code,
    this.subtitle,
    this.side,
    this.nameSemantics,
    this.report,
    this.distanceMeters,
    this.facts = const [],
    this.onShowRoute,
    this.floating = false,
  });

  static const double avatarWidth = 84;
  static const double avatarHeight = 52;

  /// Código de la ruta, en la etiqueta roja.
  final String? code;

  /// Empresa.
  final String title;

  /// Sentido con origen y destino, o el apodo de la ruta.
  final String? subtitle;

  /// `A` (ida) o `B` (vuelta): ícono junto a [subtitle].
  final String? side;

  /// El bus de costado, de [avatarWidth] × [avatarHeight].
  final Widget avatar;

  /// Lo que identifica al bus: su placa o su número de unidad.
  final String name;
  final String? nameSemantics;

  /// Hora del último reporte GPS.
  final String? report;
  final double? distanceMeters;
  final List<String> facts;
  final VoidCallback onClose;

  /// «Ver recorrido de la ruta»; `null` oculta el botón.
  final VoidCallback? onShowRoute;

  /// Tarjeta flotante con las cuatro esquinas redondeadas, sin asa.
  final bool floating;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final inset = MediaQuery.paddingOf(context).bottom;
    final bottom = floating ? 16.0 : math.max(inset, 16.0);
    final distance = distanceMeters;
    return Material(
      color: palette.surface,
      elevation: 8,
      shadowColor: Colors.black38,
      clipBehavior: Clip.antiAlias,
      borderRadius: floating
          ? BorderRadius.circular(16)
          : const BorderRadius.vertical(top: Radius.circular(16)),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, floating ? 16 : 10, 16, bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!floating) ...[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.outline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
            // Ruta (etiqueta), empresa y sentido con origen y destino.
            Row(
              children: [
                if (code case final code?) ...[
                  _RouteTag(code: code),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.ink,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (subtitle case final subtitle?) ...[
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            if (side == 'A' || side == 'B') ...[
                              Image.asset(
                                side == 'B'
                                    ? 'assets/map/sentido_vuelta.png'
                                    : 'assets/map/sentido_ida.png',
                                width: 20,
                                height: 20,
                                excludeFromSemantics: true,
                              ),
                              const SizedBox(width: 6),
                            ],
                            Flexible(
                              child: Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.ink2,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Cerrar',
                  onPressed: onClose,
                  style: IconButton.styleFrom(
                    backgroundColor: palette.surface2,
                    foregroundColor: palette.ink2,
                    fixedSize: const Size(40, 40),
                  ),
                  icon: const Icon(Icons.close_rounded, size: 22),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Panel: bus de costado, placa y frescura del reporte.
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.surface2,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  ClipRect(child: avatar),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          semanticsLabel: nameSemantics,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.ink,
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppColors.live,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                report == null
                                    ? 'En vivo'
                                    : 'En vivo · $report',
                                style: TextStyle(
                                  color: palette.ink3,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (distance != null || facts.isNotEmpty) ...[
              const SizedBox(height: 12),
              _FactsLine(
                distance: distance == null
                    ? null
                    : '${formatDistance(distance)} de ti',
                facts: facts,
              ),
            ],
            if (onShowRoute != null) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onShowRoute,
                style: FilledButton.styleFrom(backgroundColor: palette.inverse),
                icon: const Icon(Icons.route_rounded),
                label: const Text('Ver recorrido de la ruta'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Código de la ruta en una etiqueta roja.
class _RouteTag extends StatelessWidget {
  const _RouteTag({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 44, maxWidth: 110),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        code,
        semanticsLabel: 'Ruta $code',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

/// Distancia (en rojo) y los demás datos en una línea, separados por
/// barras finas.
class _FactsLine extends StatelessWidget {
  const _FactsLine({required this.distance, required this.facts});

  final String? distance;
  final List<String> facts;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final style = TextStyle(
      color: palette.ink2,
      fontSize: 14,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final items = <Widget>[
      if (distance != null)
        Text(
          distance!,
          style: style.copyWith(
            color: palette.accentInk,
            fontWeight: FontWeight.w900,
          ),
        ),
      for (final fact in facts) Text(fact, style: style),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      // Siempre en una línea: si no cabe (tarjeta flotante, texto grande) se
      // achica en vez de partirse y dejar una barra colgando.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0)
                Container(
                  width: 1,
                  height: 14,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  color: palette.outline,
                ),
              items[i],
            ],
          ],
        ),
      ),
    );
  }
}
