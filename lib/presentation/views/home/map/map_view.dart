import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../core/format/format.dart';
import '../../../../core/geo/geo_utils.dart';
import '../../../../domain/dto/trip_plan_dto.dart';
import '../../../../domain/rules/route_rules.dart';
import '../../../../domain/rules/trip_options.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/theme_mode_controller.dart';
import '../../../widgets/bus_loader.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/transit/bus_markers.dart';
import '../../../widgets/transit/map_controls.dart';
import '../../../widgets/transit/map_icons.dart';
import '../../../widgets/transit/map_styles.dart';
import '../../../widgets/transit/bus_modal.dart';
import '../../../widgets/transit/walk_markers.dart';
import '../search/place_search_view.dart';
import '../routes/route_details_view.dart';
import '../home_providers.dart';
import 'map_state.dart';
import 'map_viewmodel.dart';
import '../trip/trip_plan_sheet.dart';
import '../trip/trip_plan_viewmodel.dart';

/// Mapa principal: botón de buses, buscar destino y ficha del bus.
class MapView extends ConsumerStatefulWidget {
  const MapView({super.key});

  @override
  ConsumerState<MapView> createState() => _MapViewState();
}

class _MapViewState extends ConsumerState<MapView> with WidgetsBindingObserver {
  GoogleMapController? _controller;
  MapIcons? _icons;
  final _busSheet = BusSheetController();
  int _pointers = 0;

  /// Modo «elegir destino»: pin central + dirección + confirmar.
  bool _pickingDestination = false;

  /// Lugar elegido en la búsqueda (píldora superior del modo destino).
  String? _pickTitle;

  // Capas del mapa: solo afectan a la vista, no al ViewModel.
  double _cameraZoom = 15;

  /// La cámara terminó centrada en el usuario (mira GPS en rojo); se apaga
  /// al tocar el mapa o al moverse la cámara a otro punto.
  bool _onUser = false;
  double _zoomBucket = 15;

  bool _traffic = false;

  /// El globo «Ver buses cerca de ti» se oculta tras el primer toque.
  bool _busHintSeen = false;

  /// Fracción de pantalla que ocupa la hoja «Formas de llegar» (vertical).
  /// El mapa reserva ese alto abajo y reencuadra el viaje en lo que queda.
  double _sheetSize = tripSheetInitialSize;

  /// Espera a que la hoja deje de moverse antes de reencuadrar: hacerlo a
  /// cada píxel del arrastre haría temblar el mapa.
  Timer? _sheetSettle;
  static const Duration _sheetSettleDelay = Duration(milliseconds: 150);

  /// Por encima de esto el mapa visible es una franja: la ruta saldría
  /// diminuta, así que se deja el encuadre como estaba.
  static const double _sheetRefitMaxSize = 0.6;

  /// Tiempo para que el margen nuevo llegue a Google Maps antes de encuadrar.
  static const Duration _marginApplyDelay = Duration(milliseconds: 80);

  /// Lo último que se encuadró (el viaje o el tramo tocado): es lo que se
  /// vuelve a encuadrar al mover la hoja.
  List<LatLng> _framed = const [];

  /// El usuario movió el mapa con el dedo después del último encuadre: se
  /// respeta su vista y la hoja ya no lo reencuadra.
  bool _userFramed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(mapViewModelProvider.notifier).init();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ratio = MediaQuery.devicePixelRatioOf(context);
    if (_icons?.devicePixelRatio != ratio) {
      _icons?.dispose();
      _icons = MapIcons(ratio)..addListener(_onIconsReady);
    }
  }

  void _onIconsReady() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    // Vuelve de Ajustes con el permiso concedido.
    if (lifecycle == AppLifecycleState.resumed) {
      ref.read(mapViewModelProvider.notifier).recheckPermission();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sheetSettle?.cancel();
    _icons?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(mapViewModelProvider.select((s) => s.status));
    return switch (status) {
      MapStatus.initial || MapStatus.loading => const Scaffold(
        body: Center(
          child: BusLoader(
            title: 'Preparando el mapa…',
            subtitle: 'Conectando ubicación y rutas en vivo',
          ),
        ),
      ),
      MapStatus.permissionDenied || MapStatus.gpsDisabled =>
        _LocationBlockedView(gpsDisabled: status == MapStatus.gpsDisabled),
      MapStatus.display => _buildMap(context),
    };
  }

  Widget _buildMap(BuildContext context) {
    final state = ref.watch(mapViewModelProvider);
    final viewModel = ref.read(mapViewModelProvider.notifier);
    final icons = _icons!;
    final padding = MediaQuery.paddingOf(context);
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final start = state.cameraCenter ?? state.userLocation ?? limaCenter;

    final trip = ref.watch(tripPlanViewModelProvider);
    final tripOpen = trip.isOpen && !_pickingDestination;
    // Con «Formas de llegar» abierto el ViewModel deja solo los buses que
    // sirven a la opción del mapa (`TripBusFilter`); los demás confunden.
    ref.listen(
      tripPlanViewModelProvider.select(
        (t) => t.isOpen ? t.selectedOption : null,
      ),
      (previous, next) {
        _syncTripFilter();
        final board = next?.boardAt?.position;
        if (board != null && board != previous?.boardAt?.position) {
          _loadTripBuses();
        }
      },
    );
    ref.listen(
      routesSearchViewModelProvider.select((s) => s.routes),
      (_, _) => _syncTripFilter(),
    );
    final markers = buildBusMarkers(
      buses: state.buses,
      interpolated: state.interpolated,
      selectedPlate: state.selectedPlate,
      icons: icons,
      onTap: viewModel.selectBus,
    );
    if (buildUserMarker(state.userLocation, icons) case final user?) {
      markers.add(user);
    }
    final destination = state.destination;
    if (destination != null && !_pickingDestination) {
      final pinB = icons.tripDestination();
      markers.add(
        Marker(
          markerId: const MarkerId('destination'),
          position: destination,
          icon:
              pinB ??
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
          anchor: pinB == null ? const Offset(0.5, 1) : MapIcons.beaconAnchor,
          zIndexInt: 6,
          infoWindow: InfoWindow(title: state.destinationLabel),
        ),
      );
    }

    final polylines = <Polyline>{};
    if (tripOpen) {
      _addTripOverlays(trip, icons, markers, polylines);
    }
    ref.listen(
      tripPlanViewModelProvider.select(
        (t) => (t.status, t.selected, t.options.length),
      ),
      (previous, next) {
        if (next.$1 == TripPlanStatus.ready && previous != next) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _fitTrip());
          // El catálogo reconoce los buses de cada tramo (`busesForTrip`).
          ref.read(routesSearchViewModelProvider.notifier).load();
        }
      },
    );
    final screenHeight = MediaQuery.sizeOf(context).height;

    ref.listen(mapViewModelProvider.select((s) => s.selectedPlate), (_, plate) {
      if (plate == null) {
        _busSheet.close();
      } else if (!_busSheet.isOpen) {
        // Con «Formas de llegar» abierto la ficha va al centro, no apilada.
        _openBusSheet(centered: tripOpen);
      }
    });
    return Scaffold(
      body: Stack(
        children: [
          Listener(
            // Congela los marcadores mientras hay un dedo sobre el mapa:
            // si cambian durante el toque, Google Maps lo cancela.
            onPointerDown: (_) {
              _pointers++;
              _setMapTouching(true);
              // Al mover el mapa a mano deja de estar centrado en ti.
              if (_onUser) setState(() => _onUser = false);
            },
            // Arrastrar o hacer zoom con el dedo es encuadrar a mano.
            onPointerMove: (_) => _userFramed = true,
            onPointerUp: (_) => _releasePointer(),
            onPointerCancel: (_) => _releasePointer(),
            child: GoogleMap(
              initialCameraPosition: CameraPosition(target: start, zoom: 15),
              markers: markers,
              polylines: polylines,
              style: context.isDark ? darkMapStyle : lightMapStyle,
              trafficEnabled: _traffic,
              myLocationButtonEnabled: false,
              mapToolbarEnabled: false,
              zoomControlsEnabled: false,
              compassEnabled: false,
              padding: EdgeInsets.only(
                top: padding.top + 64,
                // Horizontal: el recorrido no queda bajo el panel izquierdo.
                left: tripOpen && landscape ? _tripPanelWidth : 0,
                // Vertical con viaje: el recorrido no queda bajo los botones
                // de capas de la derecha.
                right: tripOpen && !landscape ? 72 : 0,
                // Con la hoja abierta del todo no quedaría alto para encuadrar y
                // el mapa se alejaría hasta mostrar el continente.
                bottom: tripOpen && !landscape
                    ? screenHeight * math.min(_sheetSize, _sheetRefitMaxSize)
                    : padding.bottom + 24,
              ),
              onMapCreated: (controller) => _controller = controller,
              onCameraMove: (position) {
                viewModel.onCameraMove(position.target);
                _cameraZoom = position.zoom;
              },
              onCameraIdle: () {
                viewModel.onCameraIdle();
                // Los puntitos a pie se reparten según el zoom (por
                // niveles enteros, para no redibujar a cada paso).
                final bucket = _cameraZoom.roundToDouble();
                if (bucket != _zoomBucket) {
                  setState(() => _zoomBucket = bucket);
                }
                // La mira GPS queda roja solo si la cámara terminó sobre ti
                // (un viaje o un destino la mueven a otro lado).
                final idle = ref.read(mapViewModelProvider);
                final here = idle.userLocation;
                final target = idle.cameraCenter;
                final onUser =
                    here != null &&
                    target != null &&
                    distanceMeters(here, target) < 30;
                if (onUser != _onUser) setState(() => _onUser = onUser);
                if (_pickingDestination) {
                  final center = ref.read(mapViewModelProvider).cameraCenter;
                  if (center != null) {
                    ref
                        .read(placeAddressViewModelProvider.notifier)
                        .onPinMoved(center);
                  }
                }
              },
              onTap: (_) => viewModel.clearSelection(),
            ),
          ),
          if (_pickingDestination)
            Consumer(
              builder: (context, ref, _) {
                final address = ref.watch(placeAddressViewModelProvider);
                return CenterPin(
                  label: address.loading ? null : address.displayLabel,
                );
              },
            ),
          Positioned(
            top: padding.top + 12,
            // Horizontal con panel abierto: la búsqueda arranca a su derecha.
            left: tripOpen && landscape ? _tripPanelWidth + 16 : 16,
            right: 16,
            child: _pickingDestination
                ? _PickTopBar(
                    title: _pickTitle ?? 'Elige tu destino',
                    onBack: _cancelDestination,
                  )
                : _TopArea(
                    state: state,
                    landscape: landscape,
                    tripBusCount: tripOpen ? state.buses.length : null,
                    layers: MapLayerButtons(
                      dark: context.isDark,
                      traffic: _traffic,
                      onDark: () => ref
                          .read(themeModeProvider.notifier)
                          .toggle(Theme.of(context).brightness),
                      onTraffic: () => setState(() => _traffic = !_traffic),
                      // Con viaje la consulta va al paradero donde se sube.
                      onRefreshBuses:
                          tripOpen && trip.selectedOption?.boardAt != null
                          ? _loadTripBuses
                          : null,
                      refreshingBuses:
                          state.streamStatus == BusStreamStatus.loading,
                    ),
                    onSearch: _openSearch,
                    onSearchHere: viewModel.searchHere,
                    onRetry: () => viewModel.showBuses(),
                    onClearDestination: _closeTrip,
                  ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: padding.bottom + 16,
            child: _pickingDestination
                ? _DestinationControls(
                    onMyLocation: _goToUser,
                    onUser: _onUser,
                    onConfirm: _confirmDestination,
                    onCancel: _cancelDestination,
                  )
                : tripOpen
                ? const SizedBox.shrink()
                : _MapControls(
                    state: state,
                    showBusHint: !_busHintSeen && !state.busesVisible,
                    onToggleBuses: () {
                      setState(() => _busHintSeen = true);
                      state.busesVisible
                          ? viewModel.hideBuses()
                          : viewModel.showBuses();
                    },
                    onMyLocation: _goToUser,
                    onUser: _onUser,
                  ),
          ),
          if (tripOpen)
            if (landscape)
              Positioned(
                top: 0,
                left: 0,
                bottom: 0,
                child: SizedBox(
                  width: _tripPanelWidth,
                  child: TripPlanSheet(
                    state: trip,
                    sidePanel: true,
                    onSelect: ref
                        .read(tripPlanViewModelProvider.notifier)
                        .select,
                    onRetry: ref.read(tripPlanViewModelProvider.notifier).retry,
                    onClose: _closeTrip,
                    onOpenRoute: _openTripRoute,
                    followed: state.followedLine,
                  ),
                ),
              )
            else
              Positioned.fill(
                child: NotificationListener<DraggableScrollableNotification>(
                  onNotification: (n) {
                    _onSheetMoved(n.extent);
                    return false;
                  },
                  child: TripPlanSheet(
                    state: trip,
                    onSelect: ref
                        .read(tripPlanViewModelProvider.notifier)
                        .select,
                    onRetry: ref.read(tripPlanViewModelProvider.notifier).retry,
                    onClose: _closeTrip,
                    onOpenRoute: _openTripRoute,
                    followed: state.followedLine,
                  ),
                ),
              ),
        ],
      ),
    );
  }

  /// Tramos de la opción elegida :
  /// a pie con guiones oscuros sobre borde blanco y una burbuja «N min» en
  /// el tramo más largo; bus en rojo con borde blanco, círculo con bus donde
  /// se sube y cuadrado donde se baja; inicio «A».
  void _addTripOverlays(
    TripPlanState trip,
    MapIcons icons,
    Set<Marker> markers,
    Set<Polyline> polylines,
  ) {
    if (trip.from case final from?) {
      if (icons.tripOrigin() case final origin?) {
        markers.add(
          Marker(
            markerId: const MarkerId('trip_origin'),
            position: from,
            icon: origin,
            anchor: MapIcons.beaconAnchor,
            zIndexInt: 6,
            infoWindow: const InfoWindow(title: 'Inicio'),
          ),
        );
      }
    }
    final option = trip.selectedOption;
    if (option == null) return;
    final walkDot = icons.walkDot();
    final boardIcon = icons.tripBoard();
    final alightIcon = icons.tripStop();
    TripLegDto? longestWalk;
    for (final (i, leg) in option.legs.indexed) {
      final id = 'trip_$i';
      final bus = leg.isBus;
      if (bus) {
        polylines
          ..add(
            Polyline(
              polylineId: PolylineId('${id}_edge'),
              points: leg.path,
              color: Colors.white,
              width: 10,
              zIndex: 3,
              jointType: JointType.round,
              startCap: Cap.roundCap,
              endCap: Cap.roundCap,
            ),
          )
          ..add(
            Polyline(
              polylineId: PolylineId(id),
              points: leg.path,
              color: AppColors.accent,
              width: 6,
              zIndex: 4,
              jointType: JointType.round,
              startCap: Cap.roundCap,
              endCap: Cap.roundCap,
            ),
          );
      } else {
        markers.addAll(
          walkDots(
            idPrefix: id,
            path: leg.path,
            zoom: _zoomBucket,
            icon: walkDot,
          ),
        );
      }
      if (bus) {
        if (boardIcon != null) {
          markers.add(
            Marker(
              markerId: MarkerId('${id}_sube'),
              position: leg.from.position,
              icon: boardIcon,
              anchor: MapIcons.tripAnchor,
              zIndexInt: 5,
              infoWindow: InfoWindow(
                title: 'Sube aquí: ${leg.from.name}',
                snippet: 'Ruta ${leg.routeCode}',
              ),
            ),
          );
        }
        if (alightIcon != null) {
          markers.add(
            Marker(
              markerId: MarkerId('${id}_baja'),
              position: leg.to.position,
              icon: alightIcon,
              anchor: MapIcons.tripAnchor,
              zIndexInt: 5,
              infoWindow: InfoWindow(
                title: 'Baja aquí: ${leg.to.name}',
                snippet: 'Ruta ${leg.routeCode}',
              ),
            ),
          );
        }
      } else if (longestWalk == null ||
          leg.distanceMeters > longestWalk.distanceMeters) {
        longestWalk = leg;
      }
    }
    final minutes = walkMinutes(longestWalk?.distanceMeters ?? 0);
    if (longestWalk != null && minutes >= 2) {
      final time = walkTimeMarker(
        id: 'trip_walk_time',
        path: longestWalk.path,
        minutes: minutes,
        icons: icons,
      );
      if (time != null) markers.add(time);
    }
  }

  Future<void> _fitTrip() async {
    final trip = ref.read(tripPlanViewModelProvider);
    final option = trip.selectedOption;
    if (option == null) return;
    await _fitPoints([
      for (final leg in option.legs) ...leg.path,
      if (trip.from case final from?) from,
      if (trip.to case final to?) to,
    ]);
  }

  /// La hoja cambió de alto: cuando se queda quieta, el mapa reserva ese
  /// alto abajo y vuelve a encuadrar lo último que mostró, salvo que el
  /// usuario haya movido el mapa o la hoja tape casi todo.
  void _onSheetMoved(double size) {
    _sheetSettle?.cancel();
    _sheetSettle = Timer(_sheetSettleDelay, () {
      if (!mounted || (size - _sheetSize).abs() < 0.01) return;
      setState(() => _sheetSize = size);
      if (_userFramed || size > _sheetRefitMaxSize) return;
      // El margen nuevo viaja al mapa en un mensaje aparte que sale después
      // del frame; si el encuadre se adelanta, usa el margen viejo y el
      // mapa solo se desplaza, sin acercarse.
      Future<void>.delayed(_marginApplyDelay, () {
        if (mounted && !_userFramed) _fitPoints(_framed);
      });
    });
  }

  Future<void> _fitPoints(List<LatLng> points) async {
    final controller = _controller;
    if (points.isEmpty || controller == null) return;
    _framed = points;
    _userFramed = false;
    var south = points.first.latitude, north = south;
    var west = points.first.longitude, east = west;
    for (final p in points) {
      if (p.latitude < south) south = p.latitude;
      if (p.latitude > north) north = p.latitude;
      if (p.longitude < west) west = p.longitude;
      if (p.longitude > east) east = p.longitude;
    }
    await controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(south, west),
          northeast: LatLng(north, east),
        ),
        48,
      ),
    );
  }

  void _syncTripFilter() {
    final trip = ref.read(tripPlanViewModelProvider);
    final option = trip.isOpen ? trip.selectedOption : null;
    final catalog = ref.read(routesSearchViewModelProvider).routes;
    ref
        .read(mapViewModelProvider.notifier)
        .setTripFilter(option == null ? null : TripBusFilter(option, catalog));
  }

  /// Pide (o refresca) los buses del viaje donde se sube en la opción del
  /// mapa: los que vienen a recogerte están río arriba de ese paradero.
  void _loadTripBuses() {
    final trip = ref.read(tripPlanViewModelProvider);
    final board = trip.isOpen ? trip.selectedOption?.boardAt : null;
    if (board == null) return;
    ref.read(mapViewModelProvider.notifier).showTripBuses(board.position);
  }

  void _setMapTouching(bool touching) {
    ref.read(mapViewModelProvider.notifier).setMapTouching(touching);
  }

  void _closeTrip() {
    _resetSheet();
    ref.read(tripPlanViewModelProvider.notifier).close();
    ref.read(mapViewModelProvider.notifier).clearDestination();
  }

  /// Abre el detalle de la ruta del tramo si está en el catálogo; si no, se
  /// queda en el mapa del viaje y busca sus buses solo por código.
  Future<void> _openTripRoute(TripLegDto leg) async {
    final routes = ref.read(routesSearchViewModelProvider.notifier);
    await routes.load();
    if (!mounted) return;
    final code = normalizeRouteCode(leg.routeShortName);
    final route = ref
        .read(routesSearchViewModelProvider)
        .routes
        .where((r) => normalizeRouteCode(r.code) == code)
        .firstOrNull;
    if (route == null) {
      unawaited(_fitPoints([...leg.path, leg.from.position]));
      await ref.read(mapViewModelProvider.notifier).followTripLeg(leg);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RouteDetailsView(
          route: route,
          userLocation: ref.read(mapViewModelProvider).userLocation,
        ),
      ),
    );
  }

  /// Un viaje nuevo abre la hoja en su alto inicial.
  void _resetSheet() {
    _sheetSettle?.cancel();
    _sheetSize = tripSheetInitialSize;
    _framed = const [];
    _userFramed = false;
  }

  void _releasePointer() {
    _pointers = (_pointers - 1).clamp(0, 10);
    if (_pointers == 0) _setMapTouching(false);
  }

  /// Zoom de «Mi ubicación»: vista amplia de la zona y los distritos
  /// vecinos (con 15, 16 y 17 se veía demasiado cerca).
  static const double _userZoom = 14;

  Future<void> _goToUser() async {
    final viewModel = ref.read(mapViewModelProvider.notifier);
    await viewModel.refreshUserLocation();
    final user = ref.read(mapViewModelProvider).userLocation;
    if (user == null) {
      if (mounted) {
        showAppToast(
          context,
          'Aún no tenemos tu ubicación.',
          icon: Icons.location_disabled_rounded,
          tone: ToastTone.warning,
        );
      }
      return;
    }
    // Siempre el mismo zoom: si el mapa venía alejado (un viaje completo
    // o un zoom manual), solo centrar dejaba al usuario muy lejos.
    await _controller?.animateCamera(
      CameraUpdate.newLatLngZoom(user, _userZoom),
    );
  }

  Future<void> _openSearch() async {
    final result = await Navigator.of(context).push<PlaceSearchResult>(
      MaterialPageRoute(builder: (_) => const PlaceSearchView()),
    );
    if (!mounted || result == null) return;
    ref.read(mapViewModelProvider.notifier).clearSelection();
    final address = ref.read(placeAddressViewModelProvider.notifier);
    final place = result.place;
    _pickTitle = place?.title ?? 'Elegir en el mapa';
    if (place == null) {
      // «Elegir en el mapa»: el pin empieza en el centro visible.
      final center = ref.read(mapViewModelProvider).cameraCenter;
      address.reset();
      if (center != null) address.onPinMoved(center);
      setState(() => _pickingDestination = true);
      return;
    }
    final point = LatLng(place.latitude, place.longitude);
    address.setKnown(point, place.displayName);
    setState(() => _pickingDestination = true);
    await _controller?.animateCamera(CameraUpdate.newLatLngZoom(point, 16));
  }

  void _confirmDestination() {
    final address = ref.read(placeAddressViewModelProvider);
    final point = address.point;
    if (point == null) return;
    final label = address.displayLabel;
    ref.read(mapViewModelProvider.notifier).confirmDestination(point, label);
    setState(() {
      _pickingDestination = false;
      _resetSheet();
    });
    final from = ref.read(mapViewModelProvider).userLocation;
    if (from == null) {
      showAppToast(
        context,
        'Aún no tenemos tu ubicación para calcular cómo llegar.',
        icon: Icons.location_disabled_rounded,
        tone: ToastTone.warning,
      );
      return;
    }
    ref
        .read(tripPlanViewModelProvider.notifier)
        .plan(from: from, to: point, toLabel: _pickTitle ?? label);
  }

  void _cancelDestination() {
    ref.read(placeAddressViewModelProvider.notifier).reset();
    setState(() => _pickingDestination = false);
  }

  /// Ficha del bus en hoja inferior (o diálogo al centro si [centered]); se
  /// reconstruye con cada reporte GPS.
  void _openBusSheet({bool centered = false}) {
    // El catálogo de rutas da el origen y destino del sentido; se pide una
    // sola vez y la ficha se completa cuando llega.
    ref.read(routesSearchViewModelProvider.notifier).load();
    _busSheet.open(
      context,
      onClosed: ref.read(mapViewModelProvider.notifier).clearSelection,
      centered: centered,
      builder: (sheetContext) => Consumer(
        builder: (context, ref, _) {
          final state = ref.watch(mapViewModelProvider);
          final bus = state.selectedBus;
          if (bus == null) return const SizedBox.shrink();
          final user = state.userLocation;
          final routes = ref.watch(
            routesSearchViewModelProvider.select((s) => s.routes),
          );
          return BusModal(
            bus: bus,
            route: routes.where((r) => r.matchesBus(bus)).firstOrNull,
            distanceMeters: user == null
                ? null
                : distanceMeters(user, LatLng(bus.latitude, bus.longitude)),
            floating: centered,
            onClose: _busSheet.close,
            onShowRoute: () {
              // Lee la selección antes de cerrar (al cerrar se limpia).
              _openBusRoute(bus.plate);
              _busSheet.close();
            },
          );
        },
      ),
    );
  }

  Future<void> _openBusRoute(String plate) async {
    final state = ref.read(mapViewModelProvider);
    final bus = state.selectedBus;
    if (bus == null) return;
    final routes = ref.read(routesSearchViewModelProvider.notifier);
    await routes.load();
    if (!mounted) return;
    final route = routes.routeForBus(bus);
    if (route == null) {
      showAppToast(
        context,
        'No encontramos el recorrido de esta ruta.',
        icon: Icons.route_rounded,
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            RouteDetailsView(route: route, userLocation: state.userLocation),
      ),
    );
  }
}

/// Parte superior: búsqueda, avisos y píldoras a la izquierda; capas del
/// mapa a la derecha.
/// Ancho del panel «Formas de llegar» anclado a la izquierda en horizontal.
const double _tripPanelWidth = 360;

class _TopArea extends StatelessWidget {
  const _TopArea({
    required this.state,
    this.landscape = false,
    this.tripBusCount,
    required this.layers,
    required this.onSearch,
    required this.onSearchHere,
    required this.onRetry,
    required this.onClearDestination,
  });

  final MapState state;

  /// En horizontal la píldora de búsqueda se limita en ancho (si no, se
  /// estira por toda la pantalla).
  final bool landscape;

  /// Con «Formas de llegar» abierto: cuántos buses del viaje hay en vivo.
  final int? tripBusCount;
  final Widget layers;
  final VoidCallback onSearch;
  final VoidCallback onSearchHere;
  final VoidCallback onRetry;
  final VoidCallback onClearDestination;

  @override
  Widget build(BuildContext context) {
    final error = state.streamStatus == BusStreamStatus.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: landscape ? 420 : double.infinity,
            ),
            child: _SearchPill(
              label: state.destinationLabel,
              onTap: onSearch,
              onClear: state.destination == null ? null : onClearDestination,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (state.connectionLost)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: MapNotice(
                        icon: Icons.wifi_off_rounded,
                        text: 'Conexión inestable. Reconectando…',
                        warning: true,
                      ),
                    ),
                  if (error)
                    MapNotice(
                      icon: Icons.cloud_off_rounded,
                      text: state.streamError ?? 'No pudimos cargar los buses.',
                      actionLabel: 'Reintentar',
                      onAction: onRetry,
                      warning: true,
                    ),
                  if (state.busesVisible && !error)
                    // «Buscar aquí» va al lado de «N en vivo», no en una
                    // fila propia: ocupa menos mapa.
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _LiveChip(state: state, tripBusCount: tripBusCount),
                        // Con viaje la consulta sigue al paradero del
                        // tramo: moverla a la cámara la alejaría.
                        if (state.showSearchHere && tripBusCount == null)
                          _SearchHereChip(onTap: onSearchHere),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            layers,
          ],
        ),
      ],
    );
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.label, required this.onTap, this.onClear});

  final String? label;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final hasDestination = label != null;
    return MapPill(
      height: 52,
      onTap: onTap,
      padding: const EdgeInsets.only(left: 8, right: 4),
      child: Row(
        children: [
          // Lupa o baliza del destino.
          Image.asset(
            hasDestination ? 'assets/map/destino.png' : 'assets/map/buscar.png',
            width: 38,
            height: 38,
            excludeFromSemantics: true,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label ?? '¿A dónde vas?',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: hasDestination ? FontWeight.w700 : FontWeight.w500,
                color: hasDestination
                    ? context.palette.ink
                    : context.palette.ink3,
              ),
            ),
          ),
          if (onClear != null)
            IconButton(
              tooltip: 'Quitar destino',
              onPressed: onClear,
              icon: const Icon(Icons.close),
            )
          else
            const SizedBox(width: 12),
        ],
      ),
    );
  }
}

class _LiveChip extends StatelessWidget {
  const _LiveChip({required this.state, this.tripBusCount});

  final MapState state;
  final int? tripBusCount;

  @override
  Widget build(BuildContext context) {
    final loading = state.streamStatus == BusStreamStatus.loading;
    final count = tripBusCount ?? state.buses.length;
    final label = switch (tripBusCount) {
      null => '$count en vivo',
      0 => 'Ninguno te lleva',
      1 => '1 te lleva',
      _ => '$count te llevan',
    };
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
              decoration: const BoxDecoration(
                color: AppColors.live,
                shape: BoxShape.circle,
              ),
            ),
          const SizedBox(width: 8),
          Text(
            loading ? 'Buscando buses…' : label,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Abajo a la derecha: botón de buses encima del de mi ubicación, con la
/// distancia al usuario como etiqueta sobre este último.
class _MapControls extends StatelessWidget {
  const _MapControls({
    required this.state,
    required this.showBusHint,
    required this.onToggleBuses,
    required this.onMyLocation,
    required this.onUser,
  });

  final MapState state;
  final bool showBusHint;

  /// El mapa está centrado en el usuario (desde «Mi ubicación» hasta que se
  /// toca el mapa).
  final bool onUser;
  final VoidCallback onToggleBuses;
  final VoidCallback onMyLocation;

  @override
  Widget build(BuildContext context) {
    final user = state.userLocation;
    final center = state.cameraCenter;
    final noBuses =
        state.streamStatus == BusStreamStatus.active && state.buses.isEmpty;
    final distance = state.farFromUser && user != null && center != null
        ? formatDistance(distanceMeters(user, center))
        : null;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: noBuses
              ? const MapNotice(
                  icon: Icons.directions_bus_outlined,
                  text:
                      'No hay buses a 3 km de aquí. Mueve el mapa y busca '
                      'otra zona.',
                )
              : const SizedBox.shrink(),
        ),
        const SizedBox(width: 12),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showBusHint) ...[
                  const MapHintBubble(text: 'Ver buses cerca de ti'),
                  const SizedBox(width: 8),
                ],
                // Bus, o bus tachado en rojo con los buses a la vista.
                MapAssetButton(
                  asset: state.busesVisible
                      ? 'assets/map/fab_buses_off.png'
                      : 'assets/map/fab_buses.png',
                  tooltip: state.busesVisible ? 'Ocultar buses' : 'Ver buses',
                  active: state.busesVisible,
                  onPressed: onToggleBuses,
                ),
              ],
            ),
            SizedBox(height: distance == null ? 12 : 24),
            Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                // Mira GPS; en rojo mientras el mapa sigue
                // centrado en ti.
                MapAssetButton(
                  asset: onUser
                      ? 'assets/map/fab_gps_on.png'
                      : 'assets/map/fab_gps.png',
                  tooltip: distance == null
                      ? 'Mi ubicación'
                      : 'Volver a mi ubicación, a $distance',
                  onPressed: onMyLocation,
                ),
                if (distance != null)
                  Positioned(
                    top: -14,
                    child: ExcludeSemantics(
                      child: MapTag(text: distance, onTap: onMyLocation),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

/// Modo destino, arriba: volver, lugar elegido y la ayuda.
class _PickTopBar extends ConsumerWidget {
  const _PickTopBar({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unavailable = ref.watch(
      placeAddressViewModelProvider.select((s) => s.unavailable),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            MapRoundButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'Volver',
              light: true,
              onPressed: onBack,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: MapPill(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Icon(
                      Icons.place_rounded,
                      color: context.palette.accentInk,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Center(
          child: MapPill(
            child: Text(
              unavailable
                  ? 'Sin dirección: usaremos las coordenadas'
                  : 'Mueve el mapa para ajustar el punto',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: context.palette.ink2,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Modo destino, abajo: ubicación, cancelar y «Confirmar destino».
class _DestinationControls extends ConsumerWidget {
  const _DestinationControls({
    required this.onMyLocation,
    required this.onUser,
    required this.onConfirm,
    required this.onCancel,
  });

  final VoidCallback onMyLocation;
  final bool onUser;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final address = ref.watch(placeAddressViewModelProvider);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        MapAssetButton(
          asset: onUser
              ? 'assets/map/fab_gps_on.png'
              : 'assets/map/fab_gps.png',
          tooltip: 'Mi ubicación',
          onPressed: onMyLocation,
        ),
        const SizedBox(height: 8),
        // Disco de porcelana con ✕ roja.
        MapAssetButton(
          asset: 'assets/map/cerrar.png',
          tooltip: 'Cancelar',
          onPressed: onCancel,
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: address.point == null || address.loading
                ? null
                : onConfirm,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 56),
              elevation: 4,
            ),
            icon: const Icon(Icons.check_rounded),
            label: const Text('Confirmar destino'),
          ),
        ),
      ],
    );
  }
}

class _LocationBlockedView extends ConsumerWidget {
  const _LocationBlockedView({required this.gpsDisabled});

  final bool gpsDisabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final viewModel = ref.read(mapViewModelProvider.notifier);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 72,
                height: 72,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: context.palette.accentSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  gpsDisabled
                      ? Icons.location_disabled_rounded
                      : Icons.location_off_rounded,
                  size: 34,
                  color: context.palette.accentInk,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                gpsDisabled
                    ? 'Activa la ubicación del teléfono'
                    : 'Necesitamos tu ubicación',
                textAlign: TextAlign.center,
                style: text.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'La usamos para mostrarte los buses que pasan cerca de ti. '
                'También puedes elegir un punto en el mapa.',
                textAlign: TextAlign.center,
                style: text.bodyLarge?.copyWith(color: context.palette.ink2),
              ),
              const SizedBox(height: 28),
              FilledButton(
                onPressed: viewModel.retry,
                child: const Text('Reintentar'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: viewModel.continueWithoutLocation,
                child: const Text('Elegir en el mapa'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// «↻ Buscar aquí»: píldora compacta de 34 px; el área de toque llega a
/// 48 px con el margen transparente.
class _SearchHereChip extends StatelessWidget {
  const _SearchHereChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Buscar buses en esta zona',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 7),
          child: MapPill(
            height: 34,
            padding: EdgeInsets.only(left: 9, right: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.refresh_rounded,
                  size: 16,
                  color: context.palette.accentInk,
                ),
                SizedBox(width: 4),
                Text(
                  'Buscar aquí',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: context.palette.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
