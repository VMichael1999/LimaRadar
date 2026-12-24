import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Cada `assets/...png` escrito en el código existe en el proyecto (un
/// nombre mal copiado solo fallaría al abrir esa pantalla).
void main() {
  test('los assets que nombra el código existen', () {
    final pattern = RegExp(r"'(assets/[\w/]+\.png)'");
    final missing = <String>{};
    var found = 0;
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      for (final match in pattern.allMatches(file.readAsStringSync())) {
        found++;
        final path = match.group(1)!;
        if (!File(path).existsSync()) missing.add('${file.path}: $path');
      }
    }
    expect(found, greaterThan(20));
    expect(missing, isEmpty);
  });
}
