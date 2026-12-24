import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../infrastructure/data/demo/demo_data.dart';
import 'map_state.dart';
import 'map_viewmodel.dart';

/// Ubicación fija en Lima: la demo no pide permisos ni usa el GPS.
class DemoLocationProvider implements LocationProvider {
  const DemoLocationProvider();

  @override
  Future<MapStatus?> ensurePermission({bool request = true}) async => null;

  @override
  Future<LatLng> currentPosition() async => demoUserLocation;
}
