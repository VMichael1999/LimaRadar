/// Lugar de la búsqueda o dirección de un punto del mapa.
class PlaceSuggestionDto {
  const PlaceSuggestionDto({
    required this.placeId,
    required this.displayName,
    required this.latitude,
    required this.longitude,
  });

  final String placeId;

  /// Nombre completo separado por comas: «Plaza Naranja, Zona Centro, Lima».
  final String displayName;
  final double latitude;
  final double longitude;

  /// Primer tramo del nombre.
  String get title {
    final comma = displayName.indexOf(',');
    return comma < 0 ? displayName : displayName.substring(0, comma).trim();
  }

  /// Resto del nombre, sin el país al final.
  String get subtitle {
    final parts = displayName.split(',').map((p) => p.trim()).toList();
    if (parts.length <= 1) return '';
    final rest = parts.sublist(1);
    if (rest.length > 1 && rest.last.toLowerCase() == 'perú') {
      rest.removeLast();
    }
    return rest.take(3).join(', ');
  }
}
