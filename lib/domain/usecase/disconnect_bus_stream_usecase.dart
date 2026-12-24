import '../repositories/bus_repository.dart';

/// Cierra el canal de posiciones.
class DisconnectBusStreamUseCase {
  const DisconnectBusStreamUseCase(this._repository);

  final BusRepository _repository;

  Future<void> call() => _repository.disconnect();
}
