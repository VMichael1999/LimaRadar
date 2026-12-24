import 'package:flutter_test/flutter_test.dart';
import 'package:limaradar/domain/rules/route_catalog.dart';

void main() {
  group('splitEndpoints', () {
    test('separa por « - »', () {
      final ends = splitEndpoints('Los Faroles - Plaza Naranja');
      expect(ends?.from, 'Los Faroles');
      expect(ends?.to, 'Plaza Naranja');
    });

    test('respeta guiones internos cuando hay « - »', () {
      final ends = splitEndpoints('Mirador del Sur - Este-Oeste');
      expect(ends?.from, 'Mirador del Sur');
      expect(ends?.to, 'Este-Oeste');
    });

    test('acepta un guion sin espacios', () {
      final ends = splitEndpoints('Norte-Sur');
      expect(ends?.from, 'Norte');
      expect(ends?.to, 'Sur');
    });

    test('null si falta un extremo o el texto', () {
      expect(splitEndpoints(null), isNull);
      expect(splitEndpoints('  '), isNull);
      expect(splitEndpoints('Ruta 42'), isNull);
      expect(splitEndpoints('- Plaza Naranja'), isNull);
    });
  });
}
