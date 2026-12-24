import 'package:flutter/material.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../infrastructure/utils/key_value_store.dart';

/// Modo claro u oscuro de toda la app. Empieza siguiendo al sistema; el
/// botón de la luna del mapa lo fija y la elección se guarda en el teléfono.
class ThemeModeController extends StateNotifier<ThemeMode> {
  ThemeModeController(this._store) : super(ThemeMode.system) {
    _load();
  }

  /// Índice de [ThemeMode]: 0 sistema, 1 claro, 2 oscuro.
  static const storageKey = 'theme_mode';

  final KeyValueStore _store;

  Future<void> _load() async {
    try {
      final saved = await _store.getInt(storageKey);
      // Si ya se tocó la luna mientras se leía, gana esa elección.
      if (saved == null || !mounted || state != ThemeMode.system) return;
      if (saved >= 0 && saved < ThemeMode.values.length) {
        state = ThemeMode.values[saved];
      }
    } catch (_) {
      // Sin almacenamiento (tests): se queda siguiendo al sistema.
    }
  }

  /// Pasa al modo contrario del que se ve ahora ([current]).
  void toggle(Brightness current) {
    state = current == Brightness.dark ? ThemeMode.light : ThemeMode.dark;
    _store.setInt(storageKey, state.index).catchError((_) {});
  }
}

final themeModeProvider = StateNotifierProvider<ThemeModeController, ThemeMode>(
  (_) => ThemeModeController(SharedPreferencesStore()),
);
