import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:limaradar/presentation/theme/app_theme.dart';
import 'package:limaradar/presentation/widgets/bus_loader.dart';
import 'package:limaradar/presentation/widgets/app_splash.dart';
import 'package:limaradar/presentation/widgets/transit/bus_avatar.dart';
import 'package:limaradar/presentation/widgets/transit/bus_livery.dart';

void main() {
  group('BusLoader y RadarSpinner', () {
    testWidgets('muestra el bus de la empresa elegida y semántica viva', (
      tester,
    ) async {
      final livery = BusLivery.forCompany(2);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: Center(
              child: BusLoader(
                title: 'Ruta D20',
                subtitle: 'Trazando recorrido y paraderos…',
                bus: SideBusAvatar(livery: livery),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Ruta D20'), findsOneWidget);
      expect(find.text('Trazando recorrido y paraderos…'), findsOneWidget);
      final avatar = tester.widget<SideBusAvatar>(find.byType(SideBusAvatar));
      expect(avatar.livery, livery);

      // Avanza varios frames de animación sin errores ni desbordes.
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
    });

    testWidgets('soporta texto al 200 %, modo oscuro y reducir movimiento', (
      tester,
    ) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            disableAnimations: true,
            textScaler: TextScaler.linear(2.0),
          ),
          child: MaterialApp(
            theme: buildAppTheme(Brightness.dark),
            home: const Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BusLoader(
                      title: 'Ruta D20 de nombre largo',
                      subtitle: 'Trazando recorrido y paraderos…',
                    ),
                    SizedBox(height: 12),
                    RadarSpinner(),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('AppSplashGate', () {
    testWidgets(
      'anima sobre el contenido y se desmonta por completo al terminar',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(),
            home: const AppSplashGate(
              duration: Duration(milliseconds: 1200),
              child: Scaffold(body: Center(child: Text('MAPA_LISTO'))),
            ),
          ),
        );

        // Tanto el splash como el hijo debajo están montados al arrancar.
        expect(find.text('LimaRadar'), findsOneWidget);
        expect(find.text('BUSES Y RUTAS EN TIEMPO REAL'), findsOneWidget);
        expect(find.text('MAPA_LISTO'), findsOneWidget);

        // Mitad de la animación.
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('LimaRadar'), findsOneWidget);

        // Al completarse, el overlay del splash desaparece del árbol.
        await tester.pump(const Duration(milliseconds: 700));
        await tester.pump();
        expect(find.text('LimaRadar'), findsNothing);
        expect(find.text('MAPA_LISTO'), findsOneWidget);
      },
    );

    testWidgets('con reducir movimiento termina rápido sin errores', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: AppSplashGate(child: Scaffold(body: Text('MAPA_ACCESIBLE'))),
          ),
        ),
      );

      expect(find.text('LimaRadar'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(find.text('LimaRadar'), findsNothing);
      expect(find.text('MAPA_ACCESIBLE'), findsOneWidget);
    });
  });
}
