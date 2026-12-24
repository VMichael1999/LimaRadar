import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:limaradar/presentation/widgets/app_nav_bar.dart';

const _tabs = [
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

/// Monta la barra como en HomeShell: Scaffold con `extendBody`, en una
/// pantalla de iPhone (390 × 844 pt) con 34 pt de borde inferior.
Future<List<int>> _pump(
  WidgetTester tester, {
  required bool native,
  Brightness brightness = Brightness.light,
  double textScale = 1,
}) async {
  AppNavBar.debugUseNativeBar = native;
  addTearDown(() => AppNavBar.debugUseNativeBar = null);
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final taps = <int>[];
  var index = 0;
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 844),
          padding: const EdgeInsets.only(bottom: 34),
          textScaler: TextScaler.linear(textScale),
        ),
        child: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            extendBody: true,
            body: const SizedBox.expand(),
            bottomNavigationBar: AppNavBar(
              tabs: _tabs,
              selectedIndex: index,
              onSelected: (i) {
                taps.add(i);
                setState(() => index = i);
              },
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return taps;
}

void main() {
  group('Material 3 (Android e iOS anterior a 26)', () {
    testWidgets('usa NavigationBar y no la barra nativa', (tester) async {
      await _pump(tester, native: false);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(CNTabBar), findsNothing);
    });

    testWidgets('activa con ícono relleno, inactiva con contorno', (
      tester,
    ) async {
      final taps = await _pump(tester, native: false);
      expect(find.byIcon(Icons.map), findsOneWidget);
      expect(find.byIcon(Icons.route_outlined), findsOneWidget);

      await tester.tap(find.text('Rutas'));
      await tester.pumpAndSettle();
      expect(taps, [1]);
      expect(find.byIcon(Icons.map_outlined), findsOneWidget);
      expect(find.byIcon(Icons.route), findsOneWidget);
    });

    testWidgets('áreas táctiles de al menos 44 pt y SafeArea inferior', (
      tester,
    ) async {
      await _pump(tester, native: false);
      for (final label in ['Mapa', 'Rutas']) {
        final rect = tester.getRect(
          find
              .ancestor(
                of: find.text(label),
                matching: find.byType(NavigationDestination),
              )
              .first,
        );
        expect(rect.height, greaterThanOrEqualTo(44));
        expect(rect.width, greaterThanOrEqualTo(44));
      }
      // La barra llega hasta abajo, pero sus destinos quedan por encima de
      // los 34 pt del indicador de inicio.
      expect(
        tester.getRect(find.text('Mapa')).bottom,
        lessThanOrEqualTo(844 - 34),
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    });

    testWidgets('VoiceOver/TalkBack: nombre, botón y selección', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, native: false);
      expect(
        tester.getSemantics(find.text('Mapa')),
        isSemantics(isSelected: true, isButton: true, hasTapAction: true),
      );
      expect(
        tester.getSemantics(find.text('Rutas')),
        isSemantics(isSelected: false, isButton: true, hasTapAction: true),
      );
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });

    testWidgets('texto al 200 % y modo oscuro sin desbordes', (tester) async {
      await _pump(tester, native: false, textScale: 2);
      expect(tester.takeException(), isNull);
      await _pump(tester, native: false, brightness: Brightness.dark);
      expect(tester.takeException(), isNull);
      expect(find.text('Rutas'), findsOneWidget);
    });
  });

  group('iOS 26 o más nuevo', () {
    testWidgets('usa CNTabBar con SF Symbols de contorno y relleno', (
      tester,
    ) async {
      await _pump(tester, native: true);
      expect(find.byType(NavigationBar), findsNothing);
      final bar = tester.widget<CNTabBar>(find.byType(CNTabBar));
      expect(bar.currentIndex, 0);
      expect(bar.items.map((i) => i.label), ['Mapa', 'Rutas']);
      expect(bar.items.map((i) => i.icon?.name), [
        'map',
        'point.topleft.down.to.point.bottomright.curvepath',
      ]);
      expect(bar.items.map((i) => i.activeIcon?.name), [
        'map.fill',
        'point.topleft.down.to.point.bottomright.curvepath.fill',
      ]);
      // Respeta el borde inferior: el SafeArea va por fuera del CNTabBar.
      expect(
        find.ancestor(
          of: find.byType(CNTabBar),
          matching: find.byType(SafeArea),
        ),
        findsWidgets,
      );
      // CNTabBar deja un temporizador propio corriendo tras el primer frame.
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('al tocar una pestaña avisa el índice', (tester) async {
      // En el host de los tests CNTabBar dibuja su versión Flutter.
      final taps = await _pump(tester, native: true);
      await tester.tap(find.text('Rutas'));
      await tester.pumpAndSettle();
      expect(taps, [1]);
      expect(tester.widget<CNTabBar>(find.byType(CNTabBar)).currentIndex, 1);
    });
  });
}
