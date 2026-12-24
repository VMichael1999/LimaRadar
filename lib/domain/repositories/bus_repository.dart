import '../dto/bus_info_dto.dart';

/// Contrato de acceso a las posiciones de buses.
abstract class BusRepository {
  Stream<List<BusInfoDto>> get buses;

  Future<void> startStream({
    required double latitude,
    required double longitude,
    required int radiusMeters,
    int? companyId,
  });

  void updateQuery({
    required double latitude,
    required double longitude,
    required int radiusMeters,
    int? companyId,
  });

  Future<void> disconnect();
}
