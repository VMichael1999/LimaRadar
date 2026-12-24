import 'package:flutter_test/flutter_test.dart';
import 'package:limaradar/domain/dto/route_dto.dart';
import 'package:limaradar/infrastructure/utils/key_value_store.dart';
import 'package:limaradar/presentation/views/home/routes/favorite_routes_controller.dart';

const _routeD10 = RouteDto(
  companyId: 1,
  companyName: 'Colibrí',
  id: 101,
  name: 'D10',
);
const _routeD30 = RouteDto(
  companyId: 3,
  companyName: 'Lúcuma',
  id: 301,
  name: 'D30',
);

void main() {
  test('marca, desmarca y guarda las favoritas en el teléfono', () async {
    final store = InMemoryStore();
    final favorites = FavoriteRoutesController(store);
    await Future<void>.delayed(Duration.zero);

    favorites.toggle(_routeD10);
    favorites.toggle(_routeD30);
    expect(favorites.isFavorite(_routeD10), isTrue);
    expect(store.lists[FavoriteRoutesController.storageKey], {
      '1:101',
      '3:301',
    });

    favorites.toggle(_routeD10);
    expect(favorites.isFavorite(_routeD10), isFalse);
    expect(store.lists[FavoriteRoutesController.storageKey], ['3:301']);
  });

  test('al abrir la app recupera las favoritas guardadas', () async {
    final store = InMemoryStore()
      ..lists[FavoriteRoutesController.storageKey] = ['1:101'];
    final favorites = FavoriteRoutesController(store);
    await Future<void>.delayed(Duration.zero);
    expect(favorites.isFavorite(_routeD10), isTrue);
    expect(favorites.isFavorite(_routeD30), isFalse);
  });
}
