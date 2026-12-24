import 'package:flutter_test/flutter_test.dart';
import 'package:limaradar/core/format/format.dart';

void main() {
  test('formatDistance', () {
    expect(formatDistance(347), '350 m');
    expect(formatDistance(1234), '1,2 km');
    expect(formatDistance(12600), '13 km');
    expect(formatDistance(double.nan), '—');
  });

  test('formatSpeed', () {
    expect(formatSpeed(31.6), '32 km/h');
    expect(formatSpeed(null), '—');
  });

  test('formatClock', () {
    expect(formatClock(DateTime(2025, 1, 1, 6, 5)), '06:05');
  });
}
