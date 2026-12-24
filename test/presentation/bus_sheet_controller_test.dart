import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:limaradar/presentation/widgets/transit/bus_modal.dart';

void main() {
  testWidgets('la hoja del bus se cierra, avisa y se puede volver a abrir', (
    tester,
  ) async {
    final sheet = BusSheetController();
    var closed = 0;
    late BuildContext host;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            host = context;
            return const Scaffold();
          },
        ),
      ),
    );

    Future<void> open() async {
      sheet.open(
        host,
        builder: (_) => const SizedBox(height: 200, child: Text('Ficha')),
        onClosed: () => closed++,
      );
      await tester.pumpAndSettle();
    }

    await open();
    expect(find.text('Ficha'), findsOneWidget);
    expect(sheet.isOpen, isTrue);

    sheet.close();
    // A mitad de la animación de salida ya no cuenta como abierta.
    await tester.pump(const Duration(milliseconds: 50));
    expect(sheet.isOpen, isFalse);
    await tester.pumpAndSettle();
    expect(find.text('Ficha'), findsNothing);
    expect(closed, 1);

    await open();
    expect(find.text('Ficha'), findsOneWidget);
    expect(sheet.isOpen, isTrue);
  });

  testWidgets('con viaje la ficha sale como diálogo al centro', (tester) async {
    final sheet = BusSheetController();
    var closed = 0;
    late BuildContext host;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            host = context;
            return const Scaffold();
          },
        ),
      ),
    );

    sheet.open(
      host,
      centered: true,
      builder: (_) => const SizedBox(height: 200, child: Text('Ficha')),
      onClosed: () => closed++,
    );
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    final box = tester.getRect(find.text('Ficha'));
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(box.center.dy, closeTo(screen.height / 2, 1));

    sheet.close();
    await tester.pumpAndSettle();
    expect(find.text('Ficha'), findsNothing);
    expect(sheet.isOpen, isFalse);
    expect(closed, 1);
  });
}
