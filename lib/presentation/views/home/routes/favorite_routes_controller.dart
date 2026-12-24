import 'package:flutter_riverpod/legacy.dart';

import '../../../../domain/dto/route_dto.dart';
import '../../../../infrastructure/utils/key_value_store.dart';

/// Rutas favoritas del usuario, guardadas solo en el teléfono
/// (SharedPreferences, clave [storageKey]). No se envían a ningún servicio.
class FavoriteRoutesController extends StateNotifier<Set<String>> {
  FavoriteRoutesController(this._store) : super(const {}) {
    _load();
  }

  /// Lista de claves `companyId:id`.
  static const storageKey = 'favorite_routes';

  final KeyValueStore _store;

  bool _touched = false;

  /// Clave estable de una ruta: empresa y código de ruta del catálogo.
  static String keyOf(RouteDto route) => '${route.companyId}:${route.id}';

  Future<void> _load() async {
    try {
      final saved = await _store.getStringList(storageKey);
      // Si ya se marcó una estrella mientras se leía, gana esa elección.
      if (saved == null || !mounted || _touched) return;
      state = saved.toSet();
    } catch (_) {
      // Sin almacenamiento (tests): empieza sin favoritas.
    }
  }

  bool isFavorite(RouteDto route) => state.contains(keyOf(route));

  /// Marca o desmarca [route] y lo guarda.
  void toggle(RouteDto route) {
    final id = keyOf(route);
    _touched = true;
    state = state.contains(id) ? ({...state}..remove(id)) : {...state, id};
    _store.setStringList(storageKey, state.toList()).catchError((_) {});
  }
}

final favoriteRoutesProvider =
    StateNotifierProvider<FavoriteRoutesController, Set<String>>(
      (_) => FavoriteRoutesController(SharedPreferencesStore()),
    );
