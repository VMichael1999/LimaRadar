import 'dart:async';

import '../../../../core/config/app_config.dart';
import '../../../../domain/dto/bus_info_dto.dart';
import '../../../../domain/dto/route_dto.dart';
import '../../../../domain/errors/app_failure.dart';
import '../../../../domain/rules/route_rules.dart';
import '../../../../domain/usecase/disconnect_bus_stream_usecase.dart';
import '../../../../domain/usecase/stream_buses_usecase.dart';
import '../map/map_viewmodel.dart' show limaCenter;
import 'favorite_routes_controller.dart';
import 'live_routes_controller.dart';

/// Averigua qué rutas del catálogo tienen buses en vivo: abre el canal, toma
/// una lista con los buses de toda la ciudad y lo cierra.
class CompanyLiveRoutesController extends LiveRoutesController<RouteDto> {
  CompanyLiveRoutesController({
    required StreamBusesUseCase streamBuses,
    required DisconnectBusStreamUseCase disconnectBusStream,
    Duration timeout = AppConfig.companyLiveCheckTimeout,
    super.now,
  }) : _streamBuses = streamBuses,
       _disconnectBusStream = disconnectBusStream,
       _timeout = timeout;

  final StreamBusesUseCase _streamBuses;
  final DisconnectBusStreamUseCase _disconnectBusStream;
  final Duration _timeout;

  @override
  Future<Set<String>> findLive(List<RouteDto> routes, DateTime now) async {
    final frame = Completer<List<BusInfoDto>>();
    final stream = _streamBuses(
      latitude: limaCenter.latitude,
      longitude: limaCenter.longitude,
      radiusMeters: AppConfig.cityRadiusMeters,
    );
    final subscription = stream.buses.listen(
      (buses) {
        if (!frame.isCompleted) frame.complete(buses);
      },
      // Si se cae se reconecta solo: basta con seguir esperando.
      onError: (Object _) {},
    );
    try {
      await stream.started;
      final buses = await frame.future.timeout(_timeout);
      return {
        for (final r in routes)
          if (buses.any(r.matchesBus)) FavoriteRoutesController.keyOf(r),
      };
    } on Exception {
      throw const NetworkFailure();
    } finally {
      unawaited(subscription.cancel());
      await _disconnectBusStream();
    }
  }
}
