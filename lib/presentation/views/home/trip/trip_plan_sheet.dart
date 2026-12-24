import 'package:flutter/material.dart';

import '../../../../core/format/format.dart';
import '../../../../domain/dto/trip_plan_dto.dart';
import '../../../../domain/dto/route_eta_dto.dart';
import '../../../../domain/rules/trip_options.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/skeleton.dart';
import '../../../widgets/bus_loader.dart';
import '../map/map_state.dart';
import 'trip_plan_viewmodel.dart';

/// Fracción de pantalla con la que abre la hoja (el mapa usa el resto).
const double tripSheetInitialSize = 0.5;

/// Hoja «Formas de llegar»: opciones agrupadas por
/// secuencia de buses; la elegida se dibuja en el mapa.
class TripPlanSheet extends StatelessWidget {
  const TripPlanSheet({
    super.key,
    required this.state,
    required this.onSelect,
    required this.onRetry,
    required this.onClose,
    required this.onOpenRoute,
    this.followed,
    this.controller,
    this.sidePanel = false,
  });

  final TripPlanState state;

  /// Línea fuera del catálogo cuyos buses se buscan en el mapa: su tarjeta
  /// dice en una línea corta si hay buses en vivo o si no tiene GPS.
  final FollowedLine? followed;
  final ValueChanged<int> onSelect;
  final VoidCallback onRetry;
  final VoidCallback onClose;
  final ValueChanged<TripLegDto> onOpenRoute;
  final DraggableScrollableController? controller;

  /// En horizontal la hoja se ancla como panel lateral (alto completo, ancho
  /// fijo) en vez de subir desde abajo, donde taparía casi todo el mapa.
  final bool sidePanel;

  @override
  Widget build(BuildContext context) {
    if (sidePanel) return _buildSidePanel(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return DraggableScrollableSheet(
      controller: controller,
      initialChildSize: tripSheetInitialSize,
      minChildSize: 0.22,
      maxChildSize: 0.88,
      snap: true,
      snapSizes: const [tripSheetInitialSize],
      builder: (context, scroll) {
        return Semantics(
          container: true,
          label: 'Formas de llegar',
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: context.palette.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
              boxShadow: [
                BoxShadow(
                  color: context.palette.shadow,
                  blurRadius: 30,
                  offset: Offset(0, -10),
                ),
              ],
            ),
            child: CustomScrollView(
              controller: scroll,
              slivers: [
                SliverToBoxAdapter(
                  child: _Header(state: state, onClose: onClose),
                ),
                ..._body(context),
                SliverToBoxAdapter(child: SizedBox(height: bottom + 16)),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Variante horizontal: panel de alto completo pegado al borde izquierdo.
  Widget _buildSidePanel(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Semantics(
      container: true,
      label: 'Formas de llegar',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: const BorderRadius.horizontal(
            right: Radius.circular(16),
          ),
          boxShadow: [
            BoxShadow(
              color: context.palette.shadow,
              blurRadius: 30,
              offset: const Offset(10, 0),
            ),
          ],
        ),
        child: SafeArea(
          bottom: false,
          right: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(state: state, onClose: onClose),
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    ..._body(context),
                    SliverToBoxAdapter(child: SizedBox(height: bottom + 16)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    switch (state.status) {
      case TripPlanStatus.idle:
        return const [];
      case TripPlanStatus.loading:
        // El título de la cabecera ya anuncia «Buscando formas de llegar…».
        return [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            sliver: SliverToBoxAdapter(
              child: SkeletonGroup(
                child: Column(
                  children: [
                    for (final width in const [0.82, 0.7, 0.76])
                      _OptionSkeleton(width: width),
                  ],
                ),
              ),
            ),
          ),
        ];
      case TripPlanStatus.empty:
        return [
          SliverToBoxAdapter(
            child: _Message(
              icon: Icons.directions_bus_outlined,
              title: 'No encontramos buses para este viaje',
              text: 'Prueba con otro destino o un punto cercano.',
              actionLabel: 'Cambiar destino',
              onAction: onClose,
            ),
          ),
        ];
      case TripPlanStatus.error:
        return [
          SliverToBoxAdapter(
            child: _Message(
              icon: Icons.cloud_off_rounded,
              title: state.error ?? 'No pudimos calcular las formas de llegar.',
              text: null,
              actionLabel: 'Reintentar',
              onAction: onRetry,
            ),
          ),
        ];
      case TripPlanStatus.ready:
        final total = state.options.length;
        return [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            sliver: SliverList.separated(
              itemCount: total,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final option = state.options[index];
                final selected = index == state.selected;
                return _OptionCard(
                  option: option,
                  index: index,
                  total: total,
                  selected: selected,
                  eta: state.etas[index],
                  etaLoading: state.loadingEtas.contains(index),
                  onTap: () => onSelect(index),
                  onOpenRoute: onOpenRoute,
                  followed: selected ? followed : null,
                );
              },
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Text(
                'Los minutos a pie son aproximados (4,8 km/h).',
                style: TextStyle(fontSize: 12, color: context.palette.ink3),
              ),
            ),
          ),
        ];
    }
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.state, required this.onClose});

  final TripPlanState state;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final count = state.options.length;
    final title = switch (state.status) {
      TripPlanStatus.ready =>
        count == 1 ? '1 forma de llegar' : '$count formas de llegar',
      TripPlanStatus.loading => 'Buscando formas de llegar…',
      _ => 'Formas de llegar',
    };
    final label = state.toLabel;
    return Column(
      children: [
        const SizedBox(height: 10),
        ExcludeSemantics(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: context.palette.outline,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 14),
          child: Row(
            children: [
              // Trazado: origen esmeralda, destino dorado.
              Image.asset(
                'assets/map/formas_llegar.png',
                width: 52,
                height: 52,
                excludeFromSemantics: true,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      liveRegion: true,
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                          color: context.palette.ink,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      label == null
                          ? 'Ordenadas por transbordos y caminata'
                          : 'Hasta $label',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: context.palette.ink3,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onClose,
                tooltip: 'Cerrar formas de llegar',
                icon: const Icon(Icons.close_rounded),
                color: context.palette.ink,
                iconSize: 24,
                style: IconButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  backgroundColor: context.palette.surface2,
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: context.palette.divider),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 8),
      child: Column(
        children: [
          Icon(icon, size: 36, color: context.palette.ink3),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: context.palette.ink,
            ),
          ),
          if (text != null) ...[
            const SizedBox(height: 6),
            Text(
              text!,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: context.palette.ink3),
            ),
          ],
          if (actionLabel != null) ...[
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accent,
                minimumSize: const Size(160, 48),
              ),
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

class _OptionCard extends StatefulWidget {
  const _OptionCard({
    required this.option,
    required this.index,
    required this.total,
    required this.selected,
    required this.eta,
    required this.etaLoading,
    required this.onTap,
    required this.onOpenRoute,
    this.followed,
  });

  final TripOption option;
  final int index;
  final int total;
  final bool selected;
  final RouteEtaDto? eta;
  final bool etaLoading;
  final VoidCallback onTap;
  final ValueChanged<TripLegDto> onOpenRoute;
  final FollowedLine? followed;

  @override
  State<_OptionCard> createState() => _OptionCardState();
}

class _OptionCardState extends State<_OptionCard> {
  /// La opción elegida se puede plegar con la flecha.
  bool _collapsed = false;

  @override
  void didUpdateWidget(_OptionCard old) {
    super.didUpdateWidget(old);
    if (!widget.selected) _collapsed = false;
  }

  @override
  Widget build(BuildContext context) {
    final option = widget.option;
    final index = widget.index;
    final total = widget.total;
    final selected = widget.selected;
    final expanded = selected && !_collapsed;
    final summary = tripSummary(option);
    final content = Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Opción ${index + 1} de $total',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                    color: selected
                        ? context.palette.accentText
                        : context.palette.ink3,
                  ),
                ),
              ),
              if (selected) ...[
                Container(
                  height: 26,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'En el mapa',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                SizedBox(
                  width: 48,
                  height: 48,
                  child: IconButton(
                    onPressed: () => setState(() => _collapsed = !_collapsed),
                    tooltip: expanded ? 'Ocultar detalles' : 'Ver detalles',
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      expanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      color: context.palette.accentText,
                    ),
                  ),
                ),
              ] else
                Icon(Icons.expand_more_rounded, color: context.palette.ink3),
            ],
          ),
          const SizedBox(height: 12),
          _LegChips(option: option),
          if (expanded && !option.walkOnly) ...[
            const SizedBox(height: 12),
            _StopLine(
              square: false,
              verb: 'Sube en',
              place: option.boardAt!.name,
            ),
            const SizedBox(height: 6),
            _StopLine(
              square: true,
              verb: 'Baja en',
              place: option.alightAt!.name,
            ),
          ],
          const SizedBox(height: 10),
          Text(
            summary,
            style: TextStyle(fontSize: 13, color: context.palette.ink3),
          ),
          if (expanded && !option.walkOnly) ...[
            const SizedBox(height: 12),
            Divider(height: 1, color: context.palette.divider),
            const SizedBox(height: 10),
            Text(
              'Toca una línea para ver su recorrido y sus buses en vivo',
              style: TextStyle(fontSize: 13, color: context.palette.ink3),
            ),
          ],
          if (expanded)
            for (final (i, leg) in option.busLegs.indexed) ...[
              const SizedBox(height: 10),
              _RouteCard(
                leg: leg,
                eta: i == 0 ? widget.eta : null,
                etaLoading: i == 0 && widget.etaLoading,
                followed: switch (widget.followed) {
                  final line? when line.isFor(leg.routeCode) => line,
                  _ => null,
                },
                onTap: () => widget.onOpenRoute(leg),
              ),
            ],
        ],
      ),
    );

    return Semantics(
      selected: selected,
      button: !selected,
      label: 'Opción ${index + 1} de $total. ${tripSpokenSummary(option)}',
      excludeSemantics: !selected,
      onTapHint: selected ? null : 'mostrar en el mapa',
      child: Material(
        color: selected
            ? context.palette.selectedCard
            : context.palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? AppColors.accent : context.palette.divider,
            width: selected ? 2 : 1.5,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: selected ? null : widget.onTap, child: content),
      ),
    );
  }
}

/// Fichas a pie → bus → a pie.
class _LegChips extends StatelessWidget {
  const _LegChips({required this.option});

  final TripOption option;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    final legs = option.legs;
    for (var i = 0; i < legs.length; i++) {
      final leg = legs[i];
      final Widget chip;
      if (leg.isBus) {
        chip = _Chip(
          icon: Icons.directions_bus_rounded,
          text: leg.routeCode,
          strong: true,
        );
      } else {
        final minutes = walkMinutes(leg.distanceMeters);
        // Un tramo a pie de menos de un minuto no aporta: se omite.
        if (minutes <= 1 && legs.length > 1 && leg.distanceMeters < 60) {
          continue;
        }
        chip = _Chip(
          icon: Icons.directions_walk_rounded,
          asset: 'assets/map/caminata_tramo.png',
          text: '$minutes min',
        );
      }
      if (children.isNotEmpty) {
        children.add(
          Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: context.palette.ink3,
          ),
        );
      }
      children.add(chip);
    }
    return ExcludeSemantics(
      child: Wrap(
        spacing: 4,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: children,
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.icon,
    required this.text,
    this.asset,
    this.strong = false,
  });

  final IconData icon;

  /// Imagen en lugar de [icon] (el peatón).
  final String? asset;
  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final color = strong ? Colors.white : context.palette.ink;
    return Container(
      constraints: const BoxConstraints(minHeight: 34),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: strong ? AppColors.accent : context.palette.surface2,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (asset case final asset?)
            Image.asset(
              asset,
              width: 22,
              height: 22,
              excludeFromSemantics: true,
            )
          else
            Icon(icon, size: 16, color: color),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              fontSize: strong ? 15 : 14,
              fontWeight: strong ? FontWeight.w900 : FontWeight.w700,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _StopLine extends StatelessWidget {
  const _StopLine({
    required this.square,
    required this.verb,
    required this.place,
  });

  final bool square;
  final String verb;
  final String place;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Los mismos íconos que en el mapa: subir (bus) y bajar aquí.
        Image.asset(
          square ? 'assets/map/bajar_aqui.png' : 'assets/map/subir_bus.png',
          width: 22,
          height: 22,
          excludeFromSemantics: true,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            TextSpan(
              text: '$verb ',
              children: [
                TextSpan(
                  text: place,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: context.palette.ink,
                  ),
                ),
              ],
            ),
            style: TextStyle(fontSize: 15, color: context.palette.ink3),
          ),
        ),
      ],
    );
  }
}

class _RouteCard extends StatelessWidget {
  const _RouteCard({
    required this.leg,
    required this.eta,
    required this.etaLoading,
    required this.onTap,
    this.followed,
  });

  final TripLegDto leg;
  final RouteEtaDto? eta;
  final bool etaLoading;
  final VoidCallback onTap;
  final FollowedLine? followed;

  @override
  Widget build(BuildContext context) {
    final etaText = switch (eta) {
      final RouteEtaDto e => 'Próximo bus en ${e.minutes.round()} min',
      null when etaLoading => 'Buscando el próximo bus…',
      null => null,
    };
    final details = [etaText, leg.agencyName].whereType<String>().join(' · ');
    final live = followed == null ? null : followedLineText(followed!);
    return Semantics(
      button: true,
      label:
          'Ruta ${leg.routeCode}, ${leg.routeName ?? ''}. $details. '
          '${live == null ? 'Ver recorrido y paraderos' : '$live.'}',
      excludeSemantics: true,
      child: Material(
        color: context.palette.accentSoft,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  constraints: const BoxConstraints(minWidth: 48),
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: context.palette.inverse,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    leg.routeCode,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        leg.routeName ?? 'Ruta ${leg.routeCode}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: context.palette.ink,
                        ),
                      ),
                      if (details.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            if (eta != null) ...[
                              Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: AppColors.live,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Expanded(
                              child: Text(
                                details,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: context.palette.ink2,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (followed case final line?) ...[
                        const SizedBox(height: 4),
                        _FollowedLineStatus(line: line),
                      ],
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: context.palette.accentText,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Texto corto del en vivo de una línea fuera del catálogo.
String followedLineText(FollowedLine line) => switch (line.live) {
  FollowedLineLive.searching => 'Buscando buses en vivo…',
  FollowedLineLive.live => [
    line.buses == 1
        ? '1 bus en vivo en el mapa'
        : '${line.buses} buses en vivo en el mapa',
  ].join(' · '),
  FollowedLineLive.noGps => 'Sin GPS en vivo',
};

/// Una línea bajo la empresa: radar mientras busca, punto verde con buses
/// o GPS tachado en ámbar si la línea no comparte su ubicación.
class _FollowedLineStatus extends StatelessWidget {
  const _FollowedLineStatus({required this.line});

  final FollowedLine line;

  @override
  Widget build(BuildContext context) {
    final warning = line.live == FollowedLineLive.noGps;
    final color = warning ? context.palette.warningText : context.palette.ink2;
    return Row(
      children: [
        switch (line.live) {
          FollowedLineLive.searching => const RadarSpinner(size: 12),
          FollowedLineLive.live => Container(
            width: 7,
            height: 7,
            decoration: const BoxDecoration(
              color: AppColors.live,
              shape: BoxShape.circle,
            ),
          ),
          FollowedLineLive.noGps => Icon(
            Icons.gps_off_rounded,
            size: 13,
            color: color,
          ),
        },
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            followedLineText(line),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

/// «Directo · 1,7 km a pie · 8,5 km en bus».
String tripSummary(TripOption option) {
  if (option.walkOnly) {
    return 'Solo a pie · ${formatDistance(option.walkMeters)}';
  }
  final transfers = switch (option.transfers) {
    0 => 'Directo',
    1 => '1 transbordo',
    final n => '$n transbordos',
  };
  return '$transfers · ${formatDistance(option.walkMeters)} a pie · '
      '${formatDistance(option.busMeters)} en bus';
}

/// Lo que lee VoiceOver / TalkBack de una opción.
String tripSpokenSummary(TripOption option) {
  if (option.walkOnly) {
    return 'Solo a pie, unos ${walkMinutes(option.walkMeters)} minutos.';
  }
  final buses = option.busLegs.map((l) => l.routeCode).join(', luego ');
  return 'Bus $buses. Sube en ${option.boardAt!.name}, baja en '
      '${option.alightAt!.name}. ${tripSummary(option)}.';
}

/// Tarjeta gris con la forma de una opción: «Opción i de n», fichas
/// a pie → bus → a pie y el resumen.
class _OptionSkeleton extends StatelessWidget {
  const _OptionSkeleton({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.palette.divider),
      ),
      child: SkeletonShine(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SkeletonBox(width: 96, height: 11),
            const SizedBox(height: 12),
            const Row(
              children: [
                SkeletonBox(width: 52, height: 26),
                SizedBox(width: 6),
                SkeletonBox(width: 64, height: 26, radius: 8),
                SizedBox(width: 6),
                SkeletonBox(width: 52, height: 26),
              ],
            ),
            const SizedBox(height: 12),
            SkeletonBox(widthFactor: width, height: 12),
          ],
        ),
      ),
    );
  }
}
