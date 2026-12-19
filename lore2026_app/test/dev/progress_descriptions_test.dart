import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/dev/progress_descriptions.dart';

void main() {
  test('각 편의 CM2에서 참조하는 플래그와 변수에 설명이 있다', () {
    final pattern = RegExp(r'(Flag|Variable)::\w+\("([^"]+)"');
    for (var episode = 1; episode <= 3; episode++) {
      final names = <String>{};
      for (final file in Directory(
        'assets/ep$episode',
      ).listSync(recursive: true).whereType<File>()) {
        if (!file.path.endsWith('.cm2')) continue;
        for (final match in pattern.allMatches(file.readAsStringSync())) {
          final key = match[2]!;
          if (!names.add(key)) continue;
          expect(
            progressDescription(key, variable: match[1] == 'Variable'),
            isNot(startsWith('설명 미등록')),
            reason: key,
          );
        }
      }
      expect(names, isNotEmpty);
    }
  });
}
