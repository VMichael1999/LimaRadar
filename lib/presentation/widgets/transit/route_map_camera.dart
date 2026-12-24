import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/geo/geo_utils.dart';
import '../../../domain/dto/walk_path_dto.dart';
import 'map_icons.dart';
import 'walk_markers.dart';

/// Cámara del mapa en el detalle de ruta.
///
/// Encuadra la ruta (o el camino a pie hasta el paradero más cercano, si lo
/// hay) en la parte del mapa que no tapan la hoja ni los botones,
/// y la vuelve a encuadrar al girar el teléfono y al subir o bajar la hoja,
/// como en «Formas de llegar». Si el usuario movió el mapa con el dedo, la
/// hoja ya no le cambia la vista.
mixin RouteMapCamera<T extends StatefulWidget> on State<T> {
  /// Altura inicial de la hoja (fracción de la pantalla) y ancho del panel
  /// lateral que la reemplaza en horizontal.
  static const double sheetInitial = 0.46;
  static const double panelWidth = 380;

  /// Más arriba el mapa visible es una franja y la ruta saldría diminuta: se
  /// encuadra como si la hoja llegara solo hasta aquí.
  static const double _sheetMaxFitted = 0.6;

  /// Espera a que la hoja se quede quieta: reencuadrar a cada píxel del
  /// arrastre haría temblar el mapa.
  static const Duration _sheetSettleDelay = Duration(milliseconds: 150);

  /// Tiempo para que el margen nuevo llegue a Google Maps antes de encuadrar.
  static const Duration _marginApplyDelay = Duration(milliseconds: 80);

  /// Cada cuánto se comprueba el encuadre y cuántas veces como mucho.
  static const Duration _fitCheckDelay = Duration(milliseconds: 600);
  static const int _fitMaxChecks = 12;

  /// Un camino de una cuadra se ve más de cerca que una ruta.
  static const double _walkZoom = 17;

  GoogleMapController? _controller;
  double _sheetSize = sheetInitial;
  Object? _screen;
  Rect _visibleMap = Rect.zero;
  bool _fitPending = false;
  Timer? _sheetSettle;
  Timer? _fitTimer;
  int _pointers = 0;
  Offset _pointerStart = Offset.zero;

  /// El usuario movió el mapa después del último encuadre.
  bool _userFramed = false;

  WalkPathDto? _walk;
  double _zoom = 13;

  /// Zoom con el que se reparten los puntitos, por niveles enteros para no
  /// redibujarlos a cada paso.
  double _zoomBucket = 13;
  (Object, Set<Marker>)? _walkMarkers;

  /// Puntos de la ruta que tienen que verse.
  List<LatLng> get routePoints;

  @override
  void dispose() {
    _sheetSettle?.cancel();
    _fitTimer?.cancel();
    super.dispose();
  }

  void attachMap(GoogleMapController controller) {
    _controller = controller;
    // La ruta pudo llegar antes que el mapa.
    _fitSoon();
  }

  /// Camino a pie que se dibuja; `null` = ninguno. Se llama desde `build`.
  void showWalk(WalkPathDto? walk) {
    if (identical(walk, _walk)) return;
    _walk = walk;
    // Llega después que la ruta: si el usuario ya movió el mapa, no se le toca.
    if (!_userFramed) _fitSoon();
  }

  /// Puntitos del camino a pie y burbuja con los minutos.
  Set<Marker> walkMarkers(MapIcons icons) {
    final walk = _walk;
    if (walk == null) return const {};
    final dot = icons.walkDot();
    final minutes = walk.minutes;
    final time = minutes == null
        ? null
        : walkTimeMarker(
            id: 'walk_time',
            path: walk.points,
            minutes: minutes,
            icons: icons,
          );
    // Los marcadores se piden 20 veces por segundo; los puntitos solo cambian
    // con el camino y el zoom.
    final key = (walk, _zoomBucket, dot, time?.icon);
    if (_walkMarkers case (final Object last, final markers) when last == key) {
      return markers;
    }
    final markers = {
      ...walkDots(
        idPrefix: 'walk',
        path: walk.points,
        zoom: _zoomBucket,
        icon: dot,
      ),
      if (time != null) time,
    };
    _walkMarkers = (key, markers);
    return markers;
  }

  void onCameraMove(CameraPosition position) => _zoom = position.zoom;

  void onCameraIdle() {
    final bucket = _zoom.roundToDouble();
    if (mounted && bucket != _zoomBucket) setState(() => _zoomBucket = bucket);
  }

  /// Encuadra el camino a pie o la ruta: al cargar y al cambiar de sentido.
  void fitRoute() => _fitSoon();

  /// Margen del mapa según lo que tapan la hoja y los botones. Se llama desde
  /// `build`: si cambió la pantalla (giro), vuelve a encuadrar.
  EdgeInsets mapPadding(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    final size = MediaQuery.sizeOf(context);
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final padding = EdgeInsets.only(
      top: safe.top + 72,
      left: landscape ? panelWidth : 0,
      right: 64,
      bottom: landscape
          ? safe.bottom + 24
          : size.height * math.min(_sheetSize, _sheetMaxFitted),
    );
    _visibleMap = padding.deflateRect(Offset.zero & size);
    final screen = (size, safe);
    if (screen != _screen) {
      _screen = screen;
      _fitSoon();
    }
    return padding;
  }

  /// Envuelve la hoja para seguir su altura.
  Widget trackSheet(Widget sheet) =>
      NotificationListener<DraggableScrollableNotification>(
        onNotification: (notification) {
          _onSheetMoved(notification.extent);
          return false;
        },
        child: sheet,
      );

  void _onSheetMoved(double size) {
    _sheetSettle?.cancel();
    _sheetSettle = Timer(_sheetSettleDelay, () {
      if (!mounted || (size - _sheetSize).abs() < 0.01) return;
      setState(() => _sheetSize = size);
      if (_userFramed) return;
      _fitTimer?.cancel();
      _fitTimer = Timer(_marginApplyDelay, _fit);
    });
  }

  /// Envuelve el mapa para saber si hay dedos encima ([onTouching]) y si el
  /// usuario lo movió.
  Widget trackMapTouches({
    required ValueChanged<bool> onTouching,
    required Widget child,
  }) {
    void release(PointerEvent _) {
      _pointers = math.max(0, _pointers - 1);
      if (_pointers == 0) onTouching(false);
    }

    return Listener(
      onPointerDown: (event) {
        _pointers++;
        _pointerStart = event.position;
        _fitTimer?.cancel();
        onTouching(true);
      },
      onPointerMove: (event) {
        // Un toque tiembla un poco: solo cuenta si de verdad arrastra.
        if ((event.position - _pointerStart).distance > kTouchSlop) {
          _userFramed = true;
        }
      },
      onPointerUp: release,
      onPointerCancel: release,
      child: child,
    );
  }

  /// Encuadra al terminar el fotograma, una sola vez aunque lo pidan varios.
  void _fitSoon() {
    if (_fitPending) return;
    _fitPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fitPending = false;
      if (mounted) _fit();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Calcula el zoom con el tamaño que da Flutter: `newLatLngBounds` usa el de
  /// la vista nativa, que al girar aún es el anterior.
  void _fit([int checks = 0]) {
    _fitTimer?.cancel();
    final controller = _controller;
    if (!mounted || controller == null) return;
    final walk = _walk;
    final points = walk?.points ?? routePoints;
    if (points.length < 2) return;
    final bounds = boundsOf(points);
    final center = interpolateLatLng(bounds.southwest, bounds.northeast, 0.5);
    final zoom = zoomToFit(
      bounds,
      _visibleMap.size,
      // Con el camino, sitio para el ícono del paradero y la burbuja.
      padding: walk == null ? 24 : 48,
      maxZoom: walk == null ? 16 : _walkZoom,
    );
    _userFramed = false;
    controller.animateCamera(CameraUpdate.newLatLngZoom(center, zoom));
    if (checks >= _fitMaxChecks) return;
    _fitTimer = Timer(_fitCheckDelay, () async {
      final centered = await _isCentered(controller, center);
      if (!mounted || centered || _pointers > 0 || _userFramed) return;
      _fit(checks + 1);
    });
  }

  /// Si [center] quedó en medio de la parte visible. Al girar, la vista nativa
  /// cambia de tamaño segundos después y descoloca la cámara.
  Future<bool> _isCentered(
    GoogleMapController controller,
    LatLng center,
  ) async {
    final visible = _visibleMap;
    // Android responde en píxeles físicos; iOS, en puntos.
    final ratio = defaultTargetPlatform == TargetPlatform.android
        ? MediaQuery.devicePixelRatioOf(context)
        : 1.0;
    final point = await controller.getScreenCoordinate(center);
    final offset = Offset(point.x / ratio, point.y / ratio) - visible.center;
    return offset.distance < 24;
  }
}
