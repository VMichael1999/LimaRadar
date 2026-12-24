import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';
import '../../../widgets/bus_loader.dart' show RadarSpinner;
import '../../../widgets/transit/map_controls.dart' show MapNotice;
import 'companies_view.dart' show RouteSection;
import 'live_routes_controller.dart';

/// Secciones de la lista: favoritas (primero las que transmiten), con
/// buses en vivo y el resto.
List<RouteSection<T>> liveRouteSections<T>({
  required List<T> routes,
  required String Function(T route) idOf,
  required Set<String> favoriteIds,
  required LiveRoutesState live,
}) {
  final favLive = <T>[], favRest = <T>[], liveRoutes = <T>[], rest = <T>[];
  for (final route in routes) {
    final id = idOf(route);
    final transmitting = live.liveIds.contains(id);
    if (favoriteIds.contains(id)) {
      (transmitting ? favLive : favRest).add(route);
    } else {
      (transmitting ? liveRoutes : rest).add(route);
    }
  }
  final favs = [...favLive, ...favRest];
  return [
    RouteSection(label: 'Tus favoritas', star: true, routes: favs),
    RouteSection(label: 'Con buses en vivo', live: true, routes: liveRoutes),
    RouteSection(
      label: live.checked
          ? 'Sin buses en vivo'
          : favs.isEmpty && liveRoutes.isEmpty
          ? null
          : 'Otras rutas',
      routes: rest,
    ),
  ];
}

/// Aviso encima de la lista: buscando buses en vivo o no se pudo.
Widget? liveRoutesHeader(LiveRoutesState live) => switch (live) {
  LiveRoutesState(failed: true) => const MapNotice(
    icon: Icons.wifi_off_rounded,
    text:
        'Buses en vivo no disponibles por ahora. Puedes ver los '
        'recorridos y paraderos.',
    warning: true,
  ),
  LiveRoutesState(checking: true, checked: false) => const _CheckingLive(),
  _ => null,
};

/// Mientras se averigua por primera vez qué rutas tienen buses en vivo.
class _CheckingLive extends StatelessWidget {
  const _CheckingLive();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
        child: Row(
          children: [
            const RadarSpinner(size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Buscando rutas con buses en vivo…',
                style: TextStyle(
                  color: context.palette.ink2,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
