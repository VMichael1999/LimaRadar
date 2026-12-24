import '../dto/bus_info_dto.dart';
import '../repositories/bus_repository.dart';

/// Inicia (o reutiliza) el stream de posiciones de buses.
///
/// Devuelve el stream para suscribirse YA (antes de que lleguen datos) y un
/// `Future` que falla si no se pudo abrir la conexión.
class StreamBusesUseCase {
  const StreamBusesUseCase(this._repository);

  final BusRepository _repository;

  ({Stream<List<BusInfoDto>> buses, Future<void> started}) call({
    required double latitude,
    required double longitude,
    required int radiusMeters,
    int? companyId,
  }) {
    final buses = _repository.buses;
    final started = _repository.startStream(
      latitude: latitude,
      longitude: longitude,
      radiusMeters: radiusMeters,
      companyId: companyId,
    );
    return (buses: buses, started: started);
  }
}
