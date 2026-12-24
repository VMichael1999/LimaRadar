import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:limaradar/presentation/widgets/transit/map_controls.dart';

void main() {
  Widget host({VoidCallback? onRefresh, bool refreshing = false}) {
    return MaterialApp(
      home: Scaffold(
        body: MapLayerButtons(
          dark: false,
          traffic: false,
          onDark: () {},
          onTraffic: () {},
          onRefreshBuses: onRefresh,
          refreshingBuses: refreshing,
        ),
      ),
    );
  }

  testWidgets('sin viaje no hay botón de refrescar', (tester) async {
    await tester.pumpWidget(host());
    expect(find.byType(MapRefreshButton), findsNothing);
    expect(find.byType(MapAssetButton), findsNWidgets(2));
  });

  testWidgets('con viaje el círculo de refrescar va debajo del tráfico', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(host(onRefresh: () => taps++));
    final refresh = find.byType(MapRefreshButton);
    expect(refresh, findsOneWidget);
    expect(
      tester.getTopLeft(refresh).dy,
      greaterThan(tester.getTopLeft(find.byType(MapAssetButton).last).dy),
    );
    // Mismo tamaño que los demás círculos.
    expect(
      tester.getSize(refresh),
      tester.getSize(find.byType(MapAssetButton).last),
    );

    await tester.tap(refresh);
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('mientras carga el ícono gira y para al terminar', (
    tester,
  ) async {
    await tester.pumpWidget(host(onRefresh: () {}, refreshing: true));
    RotationTransition rotation() => tester.widget(
      find.descendant(
        of: find.byType(MapRefreshButton),
        matching: find.byType(RotationTransition),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(rotation().turns.value, greaterThan(0));

    await tester.pumpWidget(host(onRefresh: () {}));
    // Termina la vuelta y se detiene (pumpAndSettle no colgaría).
    await tester.pumpAndSettle();
    expect(rotation().turns.value, 1);
  });
}
