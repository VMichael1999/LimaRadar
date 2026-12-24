import '../../domain/datasources/bus_datasource.dart';
import '../../domain/dto/bus_info_dto.dart';
import '../../domain/repositories/bus_repository.dart';

class BusRepositoryImpl implements BusRepository {
  BusRepositoryImpl(this._dataSource);

  final BusDataSource _dataSource;

  @override
  Stream<List<BusInfoDto>> get buses => _dataSource.buses;

  @override
  Future<void> startStream({
    required double latitude,
    required double longitude,
    required int radiusMeters,
    int? companyId,
  }) {
    return _dataSource.connect(
      latitude: latitude,
      longitude: longitude,
      radiusMeters: radiusMeters,
      companyId: companyId,
    );
  }

  @override
  void updateQuery({
    required double latitude,
    required double longitude,
    required int radiusMeters,
    int? companyId,
  }) {
    _dataSource.updateQuery(
      latitude: latitude,
      longitude: longitude,
      radiusMeters: radiusMeters,
      companyId: companyId,
    );
  }

  @override
  Future<void> disconnect() => _dataSource.disconnect();
}
