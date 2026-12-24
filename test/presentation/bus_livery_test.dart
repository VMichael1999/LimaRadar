import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:limaradar/infrastructure/data/demo/demo_data.dart';
import 'package:limaradar/presentation/widgets/transit/bus_livery.dart';
import 'package:limaradar/presentation/widgets/transit/map_icons.dart';

void main() {
  final liveries = {
    for (final route in demoRoutes) BusLivery.forCompany(route.company.id),
  };

  test('cada empresa de ejemplo tiene su propia pintura', () {
    final companies = {for (final route in demoRoutes) route.company.id};
    expect(liveries, hasLength(companies.length));
    expect(liveries, isNot(contains(BusLivery.generic)));
    expect({for (final l in liveries) l.cacheKey}, hasLength(liveries.length));
  });

  test('una empresa sin pintura usa la genérica', () {
    expect(BusLivery.forCompany(999), BusLivery.generic);
  });

  test('dos pinturas con los mismos colores son iguales', () {
    // ignore: prefer_const_constructors
    final a = BusLivery(bodyColors: [Colors.red]);
    // ignore: prefer_const_constructors
    final b = BusLivery(bodyColors: [Colors.red]);
    expect(a, b);
    expect(a.hashCode, b.hashCode);
  });

  testWidgets('MapIcons dibuja cada bus, girado y seleccionado', (
    tester,
  ) async {
    final icons = MapIcons(2);
    final all = [...liveries, BusLivery.generic];
    bool allReady() => all.every(
      (l) =>
          icons.bus('D10', 37, livery: l) != null &&
          icons.bus('D10', 200, livery: l, selected: true) != null,
    );
    await tester.runAsync(() async {
      allReady();
      for (var i = 0; i < 100 && !allReady(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    expect(allReady(), isTrue);
    // El rumbo se agrupa de 15° en 15°: 37° y 30° comparten ícono.
    expect(
      icons.bus('D10', 30, livery: all.first),
      same(icons.bus('D10', 37, livery: all.first)),
    );
    icons.dispose();
  });
}
