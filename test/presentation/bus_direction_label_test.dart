import 'package:flutter_test/flutter_test.dart';
import 'package:limaradar/domain/dto/route_dto.dart';
import 'package:limaradar/presentation/widgets/transit/bus_modal.dart';

void main() {
  const route = RouteDto(
    companyId: 1,
    companyName: 'Colibrí',
    id: 10,
    name: '10',
    endpoints: 'Los Faroles - Plaza Naranja',
  );

  test('la ida va de origen a destino y la vuelta al revés', () {
    expect(busDirectionLabel('A', route), 'Ida · Los Faroles → Plaza Naranja');
    expect(
      busDirectionLabel('B', route),
      'Vuelta · Plaza Naranja → Los Faroles',
    );
  });

  test('sin ruta o sin origen y destino queda solo el sentido', () {
    expect(busDirectionLabel('B', null), 'Vuelta');
    expect(
      busDirectionLabel(
        'A',
        const RouteDto(companyId: 1, companyName: 'X', id: 1, name: '1'),
      ),
      'Ida',
    );
  });

  test('sin un lado válido no hay sentido', () {
    expect(busDirectionLabel('', route), isNull);
    expect(busDirectionLabel('C', route), isNull);
  });
}
