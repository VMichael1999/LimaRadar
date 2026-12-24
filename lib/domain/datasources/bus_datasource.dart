import '../dto/bus_info_dto.dart';

/// Se cortó la conexión y la fuente está reconectando.
class BusConnectionLost implements Exception {
  const BusConnectionLost();
}

/// Fuente de posiciones de buses en tiempo real.
abstract class BusDataSource {
  Stream<List<BusInfoDto>> get buses;

  /// Empieza a emitir los buses de la zona. [companyId] `null` = todas las
  /// empresas.
  Future<void> connect({
    required double latitude,
    required double longitude,
    required int radiusMeters,
    int? companyId,
  });

  /// Cambia la zona o la empresa sin reconectar.
  void updateQuery({
    required double latitude,
    required double longitude,
    required int radiusMeters,
    int? companyId,
  });

  Future<void> disconnect();
}
