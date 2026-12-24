import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/format/format.dart';
import '../../../../core/geo/geo_utils.dart';
import '../../../../domain/dto/stop_dto.dart';
import '../../../../domain/dto/route_path_dto.dart';
import '../../../../domain/dto/route_dto.dart';
import '../../../../domain/dto/route_eta_dto.dart';
import '../../../../domain/dto/walk_path_dto.dart';
import '../../../../domain/rules/route_catalog.dart';
import '../../../../domain/rules/route_rules.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/theme_mode_controller.dart';
import '../../../widgets/skeleton.dart';
import '../../../widgets/bus_loader.dart';
import '../../../widgets/transit/bus_avatar.dart';
import '../../../widgets/transit/bus_livery.dart';
import '../../../widgets/transit/bus_markers.dart';
import '../../../widgets/transit/map_controls.dart';
import '../../../widgets/transit/map_icons.dart';
import '../../../widgets/transit/map_styles.dart';
import '../../../widgets/transit/route_map_camera.dart';
import '../../../widgets/transit/route_sheet.dart';
import '../../../widgets/transit/bus_modal.dart';
import '../home_providers.dart';
import '../map/map_state.dart';
import '../map/map_viewmodel.dart';
import '../map/walk_path_provider.dart';
import 'companies_view.dart';
import 'polyline_animator.dart';
import 'route_details_viewmodel.dart';
import 'routes_search_viewmodel.dart';

/// Detalle de ruta: recorrido animado, sentido (Ida/Vuelta/Ambos),
/// paraderos en línea de tiempo y buses de la ruta.
class RouteDetailsView extends ConsumerStatefulWidget {
  const RouteDetailsView({super.key, required this.route, this.userLocation});

  final RouteDto route;
  final LatLng? userLocation;

  @override
  ConsumerState<RouteDetailsView> createState() => _RouteDetailsViewState();
}

class _RouteDetailsViewState extends ConsumerState<RouteDetailsView>
    with SingleTickerProviderStateMixin, RouteMapCamera {
  late final RouteDetailsArgs _args = (
    route: widget.route,
    userLocation: widget.userLocation,
  );
  late final AnimationController _snake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  late final SnakeLoop _snakeLoop = SnakeLoop(_snake);
  MapIcons? _icons;
  bool _traffic = false;

  /// Los paraderos se ven al pedirlos: de entrada tapan el recorrido y los
  /// buses. El más cercano sí se marca.
  bool _stopsVisible = false;
  Map<int, PolylineAnimator> _animators = {};
  List<RoutePathDto>? _animatedFor;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(routeDetailsViewModelProvider(_args).notifier).load();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ratio = MediaQuery.devicePixelRatioOf(context);
    if (_icons?.devicePixelRatio != ratio) {
      _icons?.dispose();
      _icons = MapIcons(ratio)
        ..addListener(() {
          if (mounted) setState(() {});
        });
    }
  }

  @override
  void dispose() {
    _snakeLoop.dispose();
    _snake.dispose();
    _icons?.dispose();
    super.dispose();
  }

  @override
  List<LatLng> get routePoints => [
    for (final r in ref.read(routeDetailsViewModelProvider(_args)).visiblePaths)
      ...r.points,
  ];

  @override
  Widget build(BuildContext context) {
    final provider = routeDetailsViewModelProvider(_args);
    final state = ref.watch(provider);
    final viewModel = ref.read(provider.notifier);

    ref.listen(provider.select((s) => (s.paths, s.side)), (_, next) {
      _restartSnake(ref.read(provider).visiblePaths);
    });

    final padding = MediaQuery.paddingOf(context);
    final height = MediaQuery.sizeOf(context).height;
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final selectedBus = state.selectedBus;
    final mapMargin = mapPadding(context);
    final walk = watchWalkPath(
      ref,
      state.userLocation,
      state.nearestStop?.position,
    );
    showWalk(walk);
    final sheet = _RouteSheet(
      state: state,
      walk: walk,
      initialSize: _sheetInitial,
      onSide: viewModel.setSide,
      sidePanel: landscape,
    );
    return Scaffold(
      body: Stack(
        children: [
          trackMapTouches(
            onTouching: viewModel.setMapTouching,
            child: AnimatedBuilder(
              animation: _snake,
              builder: (context, _) => GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: widget.userLocation ?? limaCenter,
                  zoom: 13,
                ),
                polylines: _polylines(state),
                markers: _markers(state, viewModel),
                style: context.isDark ? darkMapStyle : lightMapStyle,
                trafficEnabled: _traffic,
                myLocationButtonEnabled: false,
                zoomControlsEnabled: false,
                mapToolbarEnabled: false,
                compassEnabled: false,
                padding: mapMargin,
                onMapCreated: attachMap,
                onCameraMove: onCameraMove,
                onCameraIdle: onCameraIdle,
                onTap: (_) => viewModel.clearSelection(),
              ),
            ),
          ),
          // Arriba: volver y buses en vivo (izquierda); capas y buses
          // (derecha). Mismas dos familias de stop que el mapa.
          Positioned(
            top: padding.top + 12,
            // Horizontal: arranca a la derecha del panel lateral.
            left: landscape ? _detailPanelWidth + 16 : 16,
            right: 16,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MapRoundButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Volver',
                  light: true,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: state.busesVisible
                          ? _LiveBusesPill(state: state)
                          : const SizedBox.shrink(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MapLayerButtons(
                      dark: context.isDark,
                      traffic: _traffic,
                      onDark: () => ref
                          .read(themeModeProvider.notifier)
                          .toggle(Theme.of(context).brightness),
                      onTraffic: () => setState(() => _traffic = !_traffic),
                      size: MapAssetButton.compactSize,
                    ),
                    const SizedBox(height: 6),
                    MapAssetButton(
                      size: MapAssetButton.compactSize,
                      asset: state.busesVisible
                          ? 'assets/map/fab_buses_off.png'
                          : 'assets/map/fab_buses.png',
                      tooltip: state.busesVisible
                          ? 'Ocultar buses de la ruta'
                          : 'Ver buses de la ruta',
                      active: state.busesVisible,
                      onPressed: state.status != LoadStatus.ready
                          ? null
                          : state.busesVisible
                          ? viewModel.hideBuses
                          : viewModel.showBuses,
                    ),
                    const SizedBox(height: 6),
                    MapAssetButton(
                      size: MapAssetButton.compactSize,
                      asset: _stopsVisible
                          ? 'assets/map/fab_paraderos_off.png'
                          : 'assets/map/fab_paraderos.png',
                      tooltip: _stopsVisible
                          ? 'Ocultar paraderos'
                          : 'Ver paraderos',
                      active: _stopsVisible,
                      onPressed:
                          state.status != LoadStatus.ready ||
                              state.visibleStops.isEmpty
                          ? null
                          : () =>
                                setState(() => _stopsVisible = !_stopsVisible),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (state.status == LoadStatus.loading)
            Positioned(
              top: padding.top + 68,
              left: landscape ? _detailPanelWidth + 24 : 24,
              right: 24,
              bottom: landscape ? padding.bottom + 16 : height * _sheetInitial,
              child: Center(
                child: BusLoader(
                  title: 'Ruta ${state.route.name}',
                  subtitle: 'Trazando recorrido y paraderos…',
                  bus: SideBusAvatar(
                    livery: BusLivery.forCompany(state.route.companyId),
                    width: BusLoader.busWidth,
                    height: BusLoader.busHeight,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          if (state.status == LoadStatus.error)
            Center(
              child: Material(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  width: 300,
                  child: ErrorRetry(
                    icon: Icons.cloud_off_rounded,
                    message: state.error ?? 'No pudimos cargar el recorrido.',
                    onRetry: viewModel.load,
                  ),
                ),
              ),
            ),
          if (state.status == LoadStatus.ready && state.paths.isEmpty)
            const Center(
              child: SizedBox(
                width: 300,
                child: MapNotice(
                  icon: Icons.route_outlined,
                  text: 'Esta ruta aún no tiene su recorrido dibujado.',
                ),
              ),
            ),
          if (selectedBus != null)
            Positioned(
              left: landscape ? _detailPanelWidth + 16 : 16,
              right: 16,
              bottom: padding.bottom + 16,
              child: BusModal(
                bus: selectedBus,
                distanceMeters: _distanceToUser(state),
                route: state.route,
                onClose: viewModel.clearSelection,
                floating: true,
              ),
            ),
          // Con la ficha de un bus la hoja se esconde sin perder su altura: el
          // mapa sigue encuadrado para ella.
          if (landscape)
            Positioned(
              top: 0,
              left: 0,
              bottom: 0,
              width: _detailPanelWidth,
              child: Visibility(
                visible: selectedBus == null,
                maintainState: true,
                child: sheet,
              ),
            )
          else
            Visibility(
              visible: selectedBus == null,
              maintainState: true,
              child: trackSheet(sheet),
            ),
        ],
      ),
    );
  }

  /// Altura inicial de la hoja de paraderos (fracción de la pantalla).
  static const double _sheetInitial = RouteMapCamera.sheetInitial;

  double? _distanceToUser(RouteDetailsState state) {
    final user = state.userLocation;
    final bus = state.selectedBus;
    if (user == null || bus == null) return null;
    return distanceMeters(user, LatLng(bus.latitude, bus.longitude));
  }

  void _restartSnake(List<RoutePathDto> paths) {
    if (identical(paths, _animatedFor)) return;
    _animatedFor = paths;
    _animators = {for (final r in paths) r.id: PolylineAnimator(r.points)};
    _snakeLoop.start(
      reduceMotion: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
    );
    fitRoute();
  }

  /// Tres polilíneas por recorrido: borde blanco (7), fondo
  /// transparente (5) y la línea sólida animada (5).
  Set<Polyline> _polylines(RouteDetailsState state) {
    final result = <Polyline>{};
    final fraction = Curves.easeInOut.transform(_snake.value);
    for (final r in state.visiblePaths) {
      // Color del sentido (ida celeste, vuelta roja), como el selector y la
      // lista de paraderos.
      final color = AppColors.side(r.side);
      final id = r.id;
      result
        ..add(
          Polyline(
            polylineId: PolylineId('border_$id'),
            points: r.points,
            color: Colors.white,
            width: 7,
            zIndex: 1,
          ),
        )
        ..add(
          Polyline(
            polylineId: PolylineId('bg_$id'),
            points: r.points,
            color: color.withAlpha(128),
            width: 5,
            zIndex: 2,
          ),
        )
        ..add(
          Polyline(
            polylineId: PolylineId('line_$id'),
            points: _animators[id]?.prefix(fraction) ?? r.points,
            color: color,
            width: 5,
            zIndex: 3,
          ),
        );
    }
    return result;
  }

  Set<Marker> _markers(
    RouteDetailsState state,
    RouteDetailsViewModel viewModel,
  ) {
    final icons = _icons!;
    final nearest = state.nearestStop;
    final markers = buildBusMarkers(
      buses: state.buses,
      interpolated: state.interpolated,
      selectedPlate: state.selectedPlate,
      icons: icons,
      onTap: viewModel.selectBus,
    );
    markers.addAll(walkMarkers(icons));
    if (buildUserMarker(state.userLocation, icons) case final user?) {
      markers.add(user);
    }
    for (final stop in state.visibleStops) {
      final highlighted = identical(stop, nearest);
      if (!_stopsVisible && !highlighted) continue;
      final icon = icons.stop(stop.side, highlighted: highlighted);
      if (icon == null) continue;
      markers.add(
        Marker(
          markerId: MarkerId('stop_${stop.id ?? stop.name}_${stop.side}'),
          position: stop.position!,
          icon: icon,
          anchor: MapIcons.stopAnchor,
          zIndexInt: highlighted ? 1 : 0,
          infoWindow: InfoWindow(
            title: stop.name,
            snippet: [
              sideName(stop.side),
              if (stop.scheduledTime != null) stop.scheduledTime!,
            ].join(' · '),
          ),
        ),
      );
    }
    return markers;
  }
}

/// Píldora «N buses en vivo» sobre el mapa del detalle.
class _LiveBusesPill extends StatelessWidget {
  const _LiveBusesPill({required this.state});

  final RouteDetailsState state;

  @override
  Widget build(BuildContext context) {
    final loading = state.streamStatus == BusStreamStatus.loading;
    final count = state.buses.length;
    final radius = formatDistance(AppConfig.routeRadiusMeters.toDouble());
    return MapPill(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (loading)
            const RadarSpinner()
          else
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: count == 0 ? context.palette.ink3 : AppColors.live,
                shape: BoxShape.circle,
              ),
            ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              loading
                  ? 'Buscando buses…'
                  : count == 0
                  ? 'Sin buses a $radius'
                  : '$count ${count == 1 ? 'bus' : 'buses'} en vivo',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ancho del panel de detalle anclado a la izquierda en horizontal. Un poco
/// más ancho que el del viaje: aquí cabe el selector Ida/Vuelta/Ambos.
const double _detailPanelWidth = RouteMapCamera.panelWidth;

/// Hoja inferior: cabecera roja con el selector de sentido y la línea de
/// tiempo de paraderos.
class _RouteSheet extends StatelessWidget {
  const _RouteSheet({
    required this.state,
    required this.initialSize,
    required this.onSide,
    this.walk,
    this.sidePanel = false,
  });

  final RouteDetailsState state;
  final double initialSize;
  final ValueChanged<RouteSide> onSide;

  /// Camino a pie al paradero más cercano.
  final WalkPathDto? walk;

  /// En horizontal la hoja se ancla como panel lateral de alto completo.
  final bool sidePanel;

  @override
  Widget build(BuildContext context) {
    final (stops, nearestIndex) = _stops(context);
    return RouteSheet(
      sidePanel: sidePanel,
      initialSize: initialSize,
      header: _SheetHeader(state: state, onSide: onSide),
      notices: [
        if (state.connectionLost)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: MapNotice(
              icon: Icons.wifi_off_rounded,
              text: 'Conexión inestable. Reconectando…',
              warning: true,
            ),
          ),
        if (state.streamStatus == BusStreamStatus.error)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: MapNotice(
              icon: Icons.cloud_off_rounded,
              text: 'No pudimos conectar con el servicio de buses.',
              warning: true,
            ),
          ),
        if (state.stopsLoading)
          const _StopsSkeleton()
        else if (state.stops.isEmpty)
          const SheetInfoLine(
            icon: Icons.info_outline_rounded,
            text: 'Los paraderos de esta ruta aún no están disponibles.',
          )
        else if (state.userLocation == null)
          const SheetInfoLine(
            icon: Icons.location_off_outlined,
            text: 'Activa la ubicación para ver el paradero más cercano.',
          ),
      ],
      stops: stops,
      nearestIndex: nearestIndex,
      nearest: (state.nearestStop, state.side),
    );
  }

  /// Próximo bus en el paradero más cercano, o su hueco mientras se busca.
  Widget? _arrival(StopDto nearest) => switch (state.eta) {
    final eta? => _NextBus(
      eta: eta,
      stopName: nearest.name,
      walkMinutes: walk?.minutes,
    ),
    null when state.etaLoading => const _NextBusSkeleton(),
    null => null,
  };

  /// Línea de tiempo de paraderos y la posición del más cercano. Con «Ambos»
  /// se separan por sentido.
  (List<Widget>, int?) _stops(BuildContext context) {
    if (state.stopsLoading) return (const [], null);
    final stops = [...state.visibleStops];
    // Se respeta el orden en que llegan salvo que traigan uno explícito.
    if (stops.any((c) => c.order != null)) {
      stops.sort((a, b) => (a.order ?? 1 << 30).compareTo(b.order ?? 1 << 30));
    }
    final nearest = state.nearestStop;
    final user = state.userLocation;
    final rows = <Widget>[];
    int? nearestIndex;
    void addGroup(List<StopDto> group, String side) {
      final found = group.indexWhere((c) => identical(c, nearest));
      final nearestInGroup = found < 0 ? null : found;
      if (nearestInGroup != null) nearestIndex = rows.length + nearestInGroup;
      for (final (i, stop) in group.indexed) {
        final isNearest = i == nearestInGroup;
        rows.add(
          TimelineStop(
            name: stopNameWithoutSide(stop.name, side),
            side: side,
            index: i,
            count: group.length,
            nearestIndex: nearestInGroup,
            nearestMeters: isNearest && user != null
                ? distanceMeters(user, stop.position!)
                : null,
            walk: walk,
            arrival: isNearest ? _arrival(stop) : null,
            time: stop.scheduledTime,
          ),
        );
      }
    }

    if (state.side.code case final side?) {
      addGroup(stops, side);
      return (rows, nearestIndex);
    }
    bool isReturn(StopDto c) => c.side?.trim().toUpperCase() == 'B';
    final ida = [
      for (final c in stops)
        if (!isReturn(c)) c,
    ];
    final vuelta = stops.where(isReturn).toList();
    if (ida.isNotEmpty) {
      rows.add(
        _GroupTitle(
          text: 'Ida · ${directionLabel(state.route, RouteSide.a)}',
          color: context.palette.sideAText,
        ),
      );
      addGroup(ida, 'A');
    }
    if (vuelta.isNotEmpty) {
      if (ida.isNotEmpty) rows.add(const SizedBox(height: 12));
      rows.add(
        _GroupTitle(
          text: 'Vuelta · ${directionLabel(state.route, RouteSide.b)}',
          color: context.palette.sideBText,
        ),
      );
      addGroup(vuelta, 'B');
    }
    return (rows, nearestIndex);
  }
}

class _SheetHeader extends StatelessWidget {
  const _SheetHeader({required this.state, required this.onSide});

  final RouteDetailsState state;
  final ValueChanged<RouteSide> onSide;

  @override
  Widget build(BuildContext context) {
    final route = state.route;
    final code = route.code;
    return Container(
      color: AppColors.accent,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              RouteAvatar(code: route.name, size: 52, onRed: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Ruta ${route.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        if (code != null && code != route.name) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              code,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      route.companyLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.88),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _SideSelector(
            side: state.side,
            available: state.availableSides,
            onSide: onSide,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                switch (state.side) {
                  RouteSide.a => Icons.arrow_forward_rounded,
                  RouteSide.b => Icons.arrow_back_rounded,
                  RouteSide.both => Icons.swap_horiz_rounded,
                },
                size: 18,
                color: Colors.white.withValues(alpha: 0.8),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  directionLabel(route, state.side),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// «Origen → destino» según el sentido; lado A = ida.
String directionLabel(RouteDto route, RouteSide side) {
  final ends = splitEndpoints(route.endpoints);
  if (ends == null) return route.title;
  return switch (side) {
    RouteSide.a => '${ends.from} → ${ends.to}',
    RouteSide.b => '${ends.to} → ${ends.from}',
    RouteSide.both => '${ends.from} ⇄ ${ends.to}',
  };
}

/// Control segmentado Ida / Vuelta / Ambos sobre un carril translúcido.
class _SideSelector extends StatelessWidget {
  const _SideSelector({
    required this.side,
    required this.available,
    required this.onSide,
  });

  final RouteSide side;
  final Set<String> available;
  final ValueChanged<RouteSide> onSide;

  /// Placas de la ida, la vuelta y ambos sentidos.
  static const _segments = [
    (RouteSide.a, 'Ida', 'assets/map/sentido_ida.png'),
    (RouteSide.b, 'Vuelta', 'assets/map/sentido_vuelta.png'),
    (RouteSide.both, 'Ambos', 'assets/map/sentido_ambos.png'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          for (final (value, label, icon) in _segments)
            Expanded(
              child: _Segment(
                label: label,
                icon: icon,
                selected: value == side,
                enabled:
                    value.code == null ||
                    available.isEmpty ||
                    available.contains(value.code),
                onTap: () => onSide(value),
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.icon,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;

  /// Placa del sentido.
  final String icon;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? AppColors.accent
        : Colors.white.withValues(alpha: enabled ? 0.92 : 0.4);
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled && !selected ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          height: 40,
          decoration: ShapeDecoration(
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(9)),
            ),
            color: selected ? Colors.white : Colors.transparent,
            shadows: selected
                ? const [BoxShadow(color: Colors.black26, blurRadius: 6)]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Opacity(
                opacity: enabled ? 1 : 0.45,
                child: Image.asset(
                  icon,
                  width: 26,
                  height: 26,
                  excludeFromSemantics: true,
                ),
              ),
              const SizedBox(width: 6),
              // Flexible con elipsis: en el panel lateral (más estrecho) el
              // texto encoge en vez de desbordar el segmento.
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Próximo bus al pie de la tarjeta del paradero más cercano. Solo aparece si
/// hay datos.
class _NextBus extends StatelessWidget {
  const _NextBus({
    required this.eta,
    required this.stopName,
    required this.walkMinutes,
  });

  final RouteEtaDto eta;

  /// Paradero de la tarjeta: si el bus llega a otro, se dice a cuál.
  final String stopName;
  final int? walkMinutes;

  static String _time(int minutes) {
    if (minutes < 1) return '< 1 min';
    if (minutes < 60) return '$minutes min';
    final rest = minutes % 60;
    return rest == 0 ? '${minutes ~/ 60} h' : '${minutes ~/ 60} h $rest min';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final minutes = eta.minutes.round();
    final where = eta.stopName;
    final here = where == null || where.trim() == stopName.trim();
    final walk = walkMinutes;
    // Caminando se tarda más de lo que falta para que pase.
    final missed = here && walk != null && walk > minutes;
    final note = here
        ? (missed ? 'No llegas a este caminando' : null)
        : 'Llega a $where';
    final detailStyle = TextStyle(
      color: palette.ink2,
      fontSize: 13,
      fontWeight: FontWeight.w600,
    );
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Con la letra grande el tiempo baja a otra línea.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Próximo bus',
                    style: TextStyle(
                      color: palette.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (eta.plate case final plate?)
                    Text(plate, style: detailStyle),
                ],
              ),
              Text(
                _time(minutes),
                semanticsLabel: minutes < 1 ? 'en menos de 1 minuto' : null,
                style: TextStyle(
                  color: palette.ink,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          // Va aparte: a su lado, el tiempo no cabría en el panel horizontal.
          if (note != null) Text(note, style: detailStyle),
        ],
      ),
    );
  }
}

/// «Próximo bus» mientras se busca.
class _NextBusSkeleton extends StatelessWidget {
  const _NextBusSkeleton();

  @override
  Widget build(BuildContext context) {
    return const SkeletonGroup(
      label: 'Buscando el próximo bus',
      child: SkeletonShine(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 96, height: 14),
                  SizedBox(height: 8),
                  SkeletonBox(width: 64, height: 12),
                ],
              ),
            ),
            SkeletonBox(width: 72, height: 24),
          ],
        ),
      ),
    );
  }
}

/// Línea de paraderos gris mientras se cargan.
class _StopsSkeleton extends StatelessWidget {
  const _StopsSkeleton();

  @override
  Widget build(BuildContext context) {
    return SkeletonGroup(
      label: 'Cargando paraderos',
      child: Column(
        children: [
          for (final (first, _) in skeletonWidths)
            SizedBox(
              height: 52,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 14,
                    child: Column(
                      children: [
                        const SkeletonShine(
                          child: SkeletonBox(width: 14, height: 14),
                        ),
                        Expanded(
                          child: Container(
                            width: 2,
                            color: context.palette.divider,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: SkeletonShine(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 1),
                          SkeletonBox(widthFactor: first, height: 13),
                          const SizedBox(height: 7),
                          const SkeletonBox(width: 64, height: 11),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: color, fontWeight: FontWeight.w800),
      ),
    );
  }
}
