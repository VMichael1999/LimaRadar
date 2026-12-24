import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:limaradar/presentation/widgets/app_toast.dart';

void main() {
  Future<BuildContext> pumpHost(WidgetTester tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            context = c;
            return const Scaffold();
          },
        ),
      ),
    );
    return context;
  }

  testWidgets('aparece, se va solo y no deja timers', (tester) async {
    final context = await pumpHost(tester);
    showAppToast(context, 'Aún no tenemos tu ubicación.');
    await tester.pump();
    expect(find.text('Aún no tenemos tu ubicación.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Aún no tenemos tu ubicación.'), findsNothing);
  });

  testWidgets('uno a la vez: el nuevo reemplaza al anterior', (tester) async {
    final context = await pumpHost(tester);
    showAppToast(context, 'Primero');
    await tester.pump();
    showAppToast(context, 'Segundo', tone: ToastTone.warning);
    await tester.pump();
    expect(find.text('Primero'), findsNothing);
    expect(find.text('Segundo'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('se cierra al tocarlo', (tester) async {
    final context = await pumpHost(tester);
    showAppToast(context, 'Toca para cerrar');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toca para cerrar'));
    await tester.pumpAndSettle();
    expect(find.text('Toca para cerrar'), findsNothing);
  });
}
