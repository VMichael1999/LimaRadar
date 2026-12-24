import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Pintura de un bus: carrocería y franjas. El dibujo es siempre el mismo
/// (`assets/buses_layers/`); solo cambian los colores.
@immutable
class BusLivery {
  const BusLivery({required this.bodyColors, this.stripeColors = const []});

  /// Uno a tres colores: con dos, el primero es el techo y el segundo el
  /// cuerpo.
  final List<Color> bodyColors;

  /// Cero a cuatro franjas a lo largo del bus.
  final List<Color> stripeColors;

  /// Para una empresa sin paleta propia.
  static const generic = BusLivery(
    bodyColors: [Color(0xFF94A3B8)],
    stripeColors: [Color(0xFFE2E8F0)],
  );

  /// Paletas inventadas de las empresas de ejemplo, por su código.
  static const _byCompany = <int, BusLivery>{
    1: BusLivery(
      bodyColors: [Color(0xFF10B981)],
      stripeColors: [Color(0xFFFDE68A), Color(0xFF047857)],
    ),
    2: BusLivery(
      bodyColors: [Color(0xFFF8FAFC), Color(0xFF7C3AED)],
      stripeColors: [Color(0xFFF472B6)],
    ),
    3: BusLivery(
      bodyColors: [Color(0xFFF97316)],
      stripeColors: [Color(0xFFFFF7ED), Color(0xFF7C2D12), Color(0xFFFFF7ED)],
    ),
    4: BusLivery(
      bodyColors: [Color(0xFF0EA5E9), Color(0xFFF8FAFC)],
      stripeColors: [Color(0xFF0369A1)],
    ),
  };

  static BusLivery forCompany(int companyId) =>
      _byCompany[companyId] ?? generic;

  /// Clave de la pintura en la caché de íconos del mapa.
  String get cacheKey {
    String hex(List<Color> colors) => [
      for (final color in colors) color.toARGB32().toRadixString(16),
    ].join(',');
    return '${hex(bodyColors)}/${hex(stripeColors)}';
  }

  @override
  bool operator ==(Object other) =>
      other is BusLivery &&
      listEquals(other.bodyColors, bodyColors) &&
      listEquals(other.stripeColors, stripeColors);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(bodyColors), Object.hashAll(stripeColors));
}
