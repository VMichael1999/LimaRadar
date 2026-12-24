import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:limaradar/infrastructure/utils/key_value_store.dart';
import 'package:limaradar/presentation/theme/app_theme.dart';
import 'package:limaradar/presentation/theme/theme_mode_controller.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('ThemeModeController', () {
    test('empieza siguiendo al sistema y la luna alterna y guarda', () async {
      final store = InMemoryStore();
      final controller = ThemeModeController(store);
      await Future<void>.delayed(Duration.zero);
      expect(controller.state, ThemeMode.system);

      controller.toggle(Brightness.light);
      expect(controller.state, ThemeMode.dark);
      expect(store.values[ThemeModeController.storageKey], 2);

      controller.toggle(Brightness.dark);
      expect(controller.state, ThemeMode.light);
      expect(store.values[ThemeModeController.storageKey], 1);
    });

    test('recupera el modo guardado al abrir la app', () async {
      final store = InMemoryStore()..values[ThemeModeController.storageKey] = 2;
      final controller = ThemeModeController(store);
      await Future<void>.delayed(Duration.zero);
      expect(controller.state, ThemeMode.dark);
    });
  });

  group('AppPalette', () {
    for (final (name, palette) in [
      ('claro', AppPalette.light),
      ('oscuro', AppPalette.dark),
    ]) {
      test('textos legibles (4,5:1) en modo $name', () {
        for (final (label, fg) in [
          ('ink', palette.ink),
          ('ink2', palette.ink2),
          ('ink3', palette.ink3),
          ('accentInk', palette.accentInk),
          ('accentText', palette.accentText),
          ('sideAText', palette.sideAText),
        ]) {
          expect(
            _contrast(fg, palette.surface),
            greaterThanOrEqualTo(4.5),
            reason: '$label sobre surface',
          );
        }
        expect(
          _contrast(palette.warningText, palette.warningSoft),
          greaterThanOrEqualTo(4.5),
        );
        expect(_contrast(Colors.white, palette.inverse), greaterThan(7));
      });
    }

    test('el tema oscuro trae la paleta oscura', () {
      final theme = buildAppTheme(Brightness.dark);
      expect(theme.brightness, Brightness.dark);
      expect(theme.extension<AppPalette>(), AppPalette.dark);
      expect(theme.scaffoldBackgroundColor, AppPalette.dark.background);
    });
  });
}
