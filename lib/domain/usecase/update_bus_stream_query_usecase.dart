import '../repositories/bus_repository.dart';

/// Cambia la suscripción del stream en caliente.
class UpdateBusStreamQueryUseCase {
  const UpdateBusStreamQueryUseCase(this._repository);

  final BusRepository _repository;

  void call({
    required double latitude,
    required double longitude,
    required int radiusMeters,
    int? companyId,
  }) {
    _repository.updateQuery(
      latitude: latitude,
      longitude: longitude,
      radiusMeters: radiusMeters,
      companyId: companyId,
    );
  }
}
