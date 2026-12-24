import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../widgets/app_nav_bar.dart';
import 'home_providers.dart';
import 'map/map_view.dart';
import 'routes/companies_view.dart';

/// Navegación principal: Mapa y Rutas.
///
/// Barra nativa de iOS 26+ (Liquid Glass) o Material 3 en Android e iOS
/// anterior ([AppNavBar]). El cuerpo pasa por debajo de la barra
/// (`extendBody`). Con «Formas de llegar» abierto en el mapa la barra se
/// oculta: la hoja ocupa la parte de abajo y la barra le tapaba contenido.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _index = 0;

  // Cada pestaña conserva su estado (IndexedStack): el mapa no se reconstruye
  // al volver y Rutas mantiene su búsqueda y su scroll. Rutas se crea la
  // primera vez que se abre.
  bool _routesOpened = false;

  static const _tabs = [
    AppNavTab(
      icon: Icons.map_outlined,
      selectedIcon: Icons.map,
      symbol: 'map',
      selectedSymbol: 'map.fill',
      label: 'Mapa',
    ),
    AppNavTab(
      icon: Icons.route_outlined,
      selectedIcon: Icons.route,
      symbol: 'point.topleft.down.to.point.bottomright.curvepath',
      selectedSymbol: 'point.topleft.down.to.point.bottomright.curvepath.fill',
      label: 'Rutas',
    ),
  ];

  void _onSelected(int index) {
    // Al volver al mapa, Rutas queda con el buscador limpio.
    if (index == 0 && _index == 1) {
      ref.read(routesSearchViewModelProvider.notifier).onQueryChanged('');
    }
    setState(() {
      _index = index;
      if (index == 1) _routesOpened = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tripOpen = ref.watch(
      tripPlanViewModelProvider.select((t) => t.isOpen),
    );
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final body = IndexedStack(
      index: _index,
      children: [
        const MapView(),
        if (_routesOpened) const CompaniesView() else const SizedBox(),
      ],
    );

    // Horizontal: la navegación va en un riel lateral, que ocupa poco ancho
    // y libera el alto (escaso en horizontal) para el mapa y los paneles.
    if (landscape) {
      return Scaffold(
        body: SafeArea(
          bottom: false,
          child: Row(
            children: [
              NavigationRail(
                selectedIndex: _index,
                onDestinationSelected: _onSelected,
                labelType: NavigationRailLabelType.all,
                destinations: [
                  for (final tab in _tabs)
                    NavigationRailDestination(
                      icon: Icon(tab.icon),
                      selectedIcon: Icon(tab.selectedIcon),
                      label: Text(tab.label),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: body),
            ],
          ),
        ),
      );
    }

    // Vertical: barra inferior (nativa iOS 26 / Material). Con «Formas de
    // llegar» abierto en el mapa se oculta: la hoja ocupa la parte de abajo.
    return Scaffold(
      extendBody: true,
      body: body,
      bottomNavigationBar: tripOpen && _index == 0
          ? null
          : AppNavBar(
              tabs: _tabs,
              selectedIndex: _index,
              onSelected: _onSelected,
            ),
    );
  }
}
