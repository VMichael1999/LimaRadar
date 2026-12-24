import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/geo/geo_utils.dart';
import '../../../domain/dto/bus_info_dto.dart';
import '../../../infrastructure/services/bus_interpolation_service.dart';
import '../../views/home/map/map_viewmodel.dart';
import 'bus_livery.dart';
import 'map_icons.dart';

/// Marcadores de bus con ícono propio y toque consumido (sin InfoWindow).
Set<Marker> buildBusMarkers({
  required List<BusInfoDto> buses,
  required Map<String, InterpolatedBus> interpolated,
  required String? selectedPlate,
  required MapIcons icons,
  required void Function(String plate) onTap,
}) {
  final markers = <Marker>{};
  for (final bus in buses) {
    final id = busMarkerId(bus);
    final frame = interpolated[id];
    final selected = bus.plate == selectedPlate;
    final icon = icons.bus(
      bus.routeCode.isEmpty ? '—' : bus.routeCode,
      frame?.rotation ?? 0,
      livery: BusLivery.forCompany(bus.companyId),
      selected: selected,
    );
    // Se omite hasta que el ícono propio esté dibujado (un frame).
    if (icon == null) continue;
    markers.add(
      Marker(
        markerId: MarkerId(id),
        position:
            frame?.position ?? normalizeLatLng(bus.latitude, bus.longitude),
        alpha: frame?.alpha ?? 1,
        icon: icon,
        anchor: MapIcons.busAnchor,
        consumeTapEvents: true,
        // Encima de todo lo demás del mapa (paraderos, tramos, destino: ≤ 7).
        zIndexInt: selected ? 11 : 10,
        onTap: () => onTap(bus.plate),
      ),
    );
  }
  return markers;
}

/// Punto azul en la ubicación del usuario.
Marker? buildUserMarker(LatLng? position, MapIcons icons) {
  final icon = icons.user();
  if (position == null || icon == null) return null;
  return Marker(
    markerId: const MarkerId('user'),
    position: position,
    icon: icon,
    anchor: MapIcons.userAnchor,
    zIndexInt: 8,
  );
}
