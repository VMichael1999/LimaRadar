import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:limaradar/presentation/views/home/routes/polyline_animator.dart';

void main() {
  const a = LatLng(-12.0, -77.0);
  const b = LatLng(-12.01, -77.0);
  const c = LatLng(-12.02, -77.0);
  final animator = PolylineAnimator(const [a, b, c]);

  test('0 devuelve solo el inicio y 1 la línea completa', () {
    expect(animator.prefix(0), hasLength(2));
    expect(animator.prefix(0).first, a);
    expect(animator.prefix(1), const [a, b, c]);
  });

  test('la mitad termina cerca del punto medio', () {
    final half = animator.prefix(0.5);
    expect(half.last.latitude, closeTo(-12.01, 1e-6));
  });

  test('a 3/4 interpola dentro del segundo tramo', () {
    final part = animator.prefix(0.75);
    expect(part, hasLength(3));
    expect(part.last.latitude, closeTo(-12.015, 1e-5));
  });

  test('menos de 2 puntos no falla', () {
    expect(PolylineAnimator(const [a]).prefix(0.5), const [a]);
    expect(PolylineAnimator(const []).prefix(0.5), isEmpty);
  });

  group('SnakeLoop', () {
    AnimationController controller() => AnimationController(
      vsync: const TestVSync(),
      duration: const Duration(milliseconds: 1800),
    );

    testWidgets('dibuja, espera 3 s con la línea completa y repite', (
      tester,
    ) async {
      final snake = controller();
      final loop = SnakeLoop(snake)..start();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      expect(snake.value, closeTo(0.5, 0.01));
      await tester.pump(const Duration(milliseconds: 916));
      expect(snake.status, AnimationStatus.completed);

      await tester.pump(const Duration(milliseconds: 2900));
      expect(snake.value, 1);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 900));
      expect(snake.value, closeTo(0.5, 0.02));

      loop.dispose();
      snake.dispose();
    });

    testWidgets('stop deja la línea como está y no repite', (tester) async {
      final snake = controller();
      final loop = SnakeLoop(snake)..start();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1816));
      loop.stop();
      await tester.pump(const Duration(seconds: 5));
      expect(snake.value, 1);
      expect(snake.isAnimating, isFalse);
      loop.dispose();
      snake.dispose();
    });

    testWidgets('con reducir movimiento muestra la línea completa', (
      tester,
    ) async {
      final snake = controller();
      final loop = SnakeLoop(snake)..start(reduceMotion: true);
      await tester.pump(const Duration(seconds: 5));
      expect(snake.value, 1);
      expect(snake.isAnimating, isFalse);
      expect(loop.isRunning, isFalse);
      loop.dispose();
      snake.dispose();
    });
  });
}
