import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:limaradar/presentation/widgets/skeleton.dart';

void main() {
  Widget app({required bool reduceMotion, String? label = 'Cargando rutas'}) {
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Scaffold(
          body: SkeletonGroup(
            label: label,
            child: const Column(
              children: [
                SkeletonRowCard(
                  leadingSize: 64,
                  leadingRadius: 18,
                  first: 0.7,
                  second: 0.5,
                ),
                SkeletonShine(child: SkeletonBox(width: 80)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('el brillo se mueve sin parar', (tester) async {
    await tester.pumpWidget(app(reduceMotion: false));
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.hasRunningAnimations, isTrue);
    expect(find.byType(ShaderMask), findsNWidgets(2));
  });

  testWidgets('con reducir movimiento no hay brillo', (tester) async {
    await tester.pumpWidget(app(reduceMotion: true));
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.byType(ShaderMask), findsNothing);
    expect(find.byType(SkeletonBox), findsNWidgets(4));
  });

  testWidgets('el lector oye la etiqueta una vez y no las formas', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(app(reduceMotion: true));
    expect(find.bySemanticsLabel('Cargando rutas'), findsOneWidget);
    final node = tester.getSemantics(find.bySemanticsLabel('Cargando rutas'));
    expect(node.getSemanticsData().flagsCollection.isLiveRegion, isTrue);
    handle.dispose();
  });

  testWidgets('sin etiqueta no anuncia nada', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(app(reduceMotion: true, label: null));
    expect(find.bySemanticsLabel('Cargando rutas'), findsNothing);
    handle.dispose();
  });
}
