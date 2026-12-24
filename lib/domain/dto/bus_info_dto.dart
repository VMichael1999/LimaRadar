/// Posición y datos de un bus en un instante.
class BusInfoDto {
  const BusInfoDto({
    required this.plate,
    required this.latitude,
    required this.longitude,
    required this.companyId,
    required this.routeCode,
    required this.side,
    this.companyName,
    this.speed,
    this.fleetNumber,
    this.seats,
    this.reportedAt,
  });

  final String plate;
  final double latitude;
  final double longitude;
  final int companyId;
  final String routeCode;

  /// `A` (ida) o `B` (vuelta).
  final String side;
  final String? companyName;

  /// En km/h.
  final double? speed;
  final int? fleetNumber;
  final int? seats;

  /// Hora del último reporte, `HH:mm`.
  final String? reportedAt;
}
