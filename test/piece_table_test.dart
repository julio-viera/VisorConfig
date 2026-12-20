import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:visor_config/models/piece_table.dart';

void main() {
  test('Consecutive edits retain line offsets without materializing text', () {
    const initial = 'uno\r\ndos\n三\r🙂';
    final table = PieceTable(initial, indexLines(initial));
    var expected = initial;
    final random = Random(94);
    for (var i = 0; i < 500; i++) {
      final starts = indexLines(expected);
      final start = starts[random.nextInt(starts.length)];
      final end = random.nextBool() ? start : expected.length;
      final add = ['café\n', '🙂\r\n', '', 'a\nb\n'][random.nextInt(4)];
      expected = expected.replaceRange(start, end, add);
      table.replace(start, end, add);
      expect(table.length, expected.length);
      expect(
        List.generate(table.lineCount, table.lineStart),
        indexLines(expected),
      );
      expect(table.matches(expected), isTrue);
      expect(table.matches(initial), expected == initial);
      expect(table.hasSnapshot, isFalse);
    }
    expect(table.text, expected);
    expect(identical(table.text, table.text), isTrue);
  });
}
