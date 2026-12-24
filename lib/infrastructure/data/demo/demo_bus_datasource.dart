import 'dart:async';

import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/geo/geo_utils.dart';
import '../../../domain/datasources/bus_datasource.dart';
import '../../../domain/dto/bus_info_dto.dart';
import 'demo_fleet.dart';

/// Emite cada pocos segundos los buses de ejemplo de la zona pedida, como lo
/// haría un servicio en tiempo real.
class DemoBusDataSource implements BusDataSource {
  DemoBusDataSource({
    DemoFleet? fleet,
    this.interval = const Duration(seconds: 2),
    this.latency = const Duration(milliseconds: 600),
  }) : _fleet = fleet ?? DemoFleet();

  final DemoFleet _fleet;
  final Duration interval;

  /// Espera de la primera lista, para que se vea el estado de carga.
  final Duration latency;

  final _controller = StreamController<List<BusInfoDto>>.broadcast();
  Timer? _timer;
  ({LatLng center, int radiusMeters, int? companyId})? _query;

  @override
  Stream<List<BusInfoDto>> get buses => _controller.stream;

  @override
  Future<void> connect({
    required double latitude,
    required double longitude,
    required int radiusMeters,
    int? companyId,
  }) async => updateQuery(
    latitude: latitude,
    longitude: longitude,
    radiusMeters: radiusMeters,
    companyId: companyId,
  );

  @override
  void updateQuery({
    required double latitude,
    required double longitude,
    required int radiusMeters,
    int? companyId,
  }) {
    _query = (
      center: LatLng(latitude, longitude),
      radiusMeters: radiusMeters,
      companyId: companyId,
    );
    _timer?.cancel();
    _timer = Timer(latency, () {
      _emit();
      _timer = Timer.periodic(interval, (_) => _emit());
    });
  }

  @override
  Future<void> disconnect() async {
    _timer?.cancel();
    _timer = null;
    _query = null;
  }

  void _emit() {
    final query = _query;
    if (query == null) return;
    _controller.add([
      for (final bus in _fleet.buses())
        if ((query.companyId == null || bus.companyId == query.companyId) &&
            distanceMeters(query.center, LatLng(bus.latitude, bus.longitude)) <=
                query.radiusMeters)
          bus,
    ]);
  }
}
