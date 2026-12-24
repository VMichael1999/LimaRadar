import 'dart:io' show Platform;

import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Pestaña de la barra inferior.
///
/// [icon] / [selectedIcon]: íconos de Material (contorno y relleno) para la
/// `NavigationBar`. [symbol] / [selectedSymbol]: SF Symbols equivalentes
/// para la barra nativa de iOS.
class AppNavTab {
  const AppNavTab({
    required this.icon,
    required this.selectedIcon,
    required this.symbol,
    required this.selectedSymbol,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String symbol;
  final String selectedSymbol;
  final String label;
}

/// Barra de navegación inferior adaptable.
///
/// - iOS 26 o más nuevo: la barra nativa de Apple (`UITabBar` con Liquid
///   Glass) a través de `CNTabBar` de `cupertino_native_better`. El vidrio,
///   la lupa al mantener presionado y arrastrar entre pestañas, VoiceOver y
///   el visor de contenido grande son los del sistema.
/// - Android e iOS anterior a 26: `NavigationBar` de Material 3.
///
/// El `Scaffold` que la usa debe tener `extendBody: true`: el contenido pasa
/// por debajo (en iOS se ve el vidrio) y recibe la altura de la barra como
/// `MediaQuery.padding.bottom`.
class AppNavBar extends StatelessWidget {
  const AppNavBar({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<AppNavTab> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Fuerza una variante en los tests (el host de los tests no es iOS).
  @visibleForTesting
  static bool? debugUseNativeBar;

  /// iOS 26 o más nuevo. `Platform.isIOS` va primero: en macOS el paquete
  /// también diría que hay Liquid Glass.
  static bool get useNativeBar =>
      debugUseNativeBar ??
      (!kIsWeb && Platform.isIOS && PlatformVersion.isIOS26OrLater);

  @override
  Widget build(BuildContext context) {
    if (useNativeBar) {
      return NativeNavBar(
        tabs: tabs,
        selectedIndex: selectedIndex,
        onSelected: onSelected,
      );
    }
    return MaterialNavBar(
      tabs: tabs,
      selectedIndex: selectedIndex,
      onSelected: onSelected,
    );
  }
}

/// Barra nativa de iOS 26+. `UITabBar` ya dibuja la cápsula flotante
/// separada de los bordes; aquí solo se respeta el borde inferior.
class NativeNavBar extends StatelessWidget {
  const NativeNavBar({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<AppNavTab> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: CNTabBar(
        items: [
          for (final tab in tabs)
            CNTabBarItem(
              label: tab.label,
              icon: CNSymbol(tab.symbol),
              activeIcon: CNSymbol(tab.selectedSymbol),
            ),
        ],
        currentIndex: selectedIndex,
        onTap: onSelected,
        tint: AppColors.accent,
      ),
    );
  }
}

/// `NavigationBar` de Material 3 en negro con indicador rojo. Material ya da
/// ícono de contorno o relleno, áreas táctiles de 48 dp o más, animación del
/// indicador y «pestaña N de M» a TalkBack/VoiceOver.
class MaterialNavBar extends StatelessWidget {
  const MaterialNavBar({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<AppNavTab> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    const inactive = Color(0xFF9AA0AA);
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      child: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: context.palette.inverse,
          indicatorColor: AppColors.accent,
          surfaceTintColor: Colors.transparent,
          iconTheme: WidgetStateProperty.resolveWith(
            (states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? Colors.white
                  : inactive,
            ),
          ),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontSize: 12,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w800
                  : FontWeight.w600,
              color: states.contains(WidgetState.selected)
                  ? Colors.white
                  : inactive,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: onSelected,
          height: 68,
          animationDuration: const Duration(milliseconds: 250),
          destinations: [
            for (final tab in tabs)
              NavigationDestination(
                icon: Icon(tab.icon),
                selectedIcon: Icon(tab.selectedIcon),
                label: tab.label,
              ),
          ],
        ),
      ),
    );
  }
}
