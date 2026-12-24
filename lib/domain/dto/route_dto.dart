/// Ruta del catálogo.
class RouteDto {
  const RouteDto({
    required this.companyId,
    required this.companyName,
    this.companyAlias,
    required this.id,
    required this.name,
    this.code,
    this.endpoints,
  });

  final int companyId;
  final String companyName;
  final String? companyAlias;
  final int id;

  /// Nombre corto visible, p. ej. `D10`.
  final String name;

  /// Código que llevan sus buses, si es distinto del nombre.
  final String? code;

  /// «Origen - Destino».
  final String? endpoints;

  /// Texto principal de la fila: origen – destino o, si falta, el nombre.
  String get title => endpoints ?? 'Ruta $name';

  /// Nombre visible de la empresa: el alias si existe.
  String get companyLabel => companyAlias ?? companyName;

  @override
  bool operator ==(Object other) =>
      other is RouteDto && other.companyId == companyId && other.id == id;

  @override
  int get hashCode => Object.hash(companyId, id);
}
