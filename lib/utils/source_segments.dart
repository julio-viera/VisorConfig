import 'dart:collection';

import '../models/source_segment.dart';

List<SourceSegment> splitSource(String text, {int? reveal}) {
  if (text.length > 1000000 && reveal == null) return _IndexedRows(text);
  final rows = <SourceSegment>[];
  var start = 0, line = 1;
  while (start <= text.length) {
    final newline = text.indexOf('\n', start);
    final end = newline < 0 ? text.length : newline;
    var cursor = start;
    do {
      var cut = cursor + 4096 < end ? cursor + 4096 : end;
      final beforeMatch =
          reveal != null && reveal > cursor + 12 && reveal < cut;
      if (beforeMatch) {
        cut = reveal - 12;
      }
      // Do not split a UTF-16 surrogate pair.
      if (cut < end &&
          cut > cursor &&
          text.codeUnitAt(cut - 1) >= 0xD800 &&
          text.codeUnitAt(cut - 1) <= 0xDBFF) {
        cut += beforeMatch ? 1 : -1;
      }
      rows.add(SourceSegment(cursor, cut, line));
      cursor = cut;
    } while (cursor < end);
    if (newline < 0) break;
    start = end + 1;
    line++;
  }
  return rows;
}

/// Store one checkpoint per block instead of one object per source line.
/// A checkpoint includes the line end to avoid rescanning long single lines.
class _IndexedRows extends ListBase<SourceSegment> {
  _IndexedRows(this.text) {
    var start = 0, line = 1;
    while (start <= text.length) {
      final end = _lineEnd(start);
      do {
        if (_length % _stride == 0) {
          _blocks.add(SourceSegment(start, end, line));
        }
        _length++;
        start = _cut(start, end);
      } while (start < end);
      start++;
      line++;
    }
  }

  static const _stride = 128;
  final String text;
  final _blocks = <SourceSegment>[];
  int _length = 0;

  int _lineEnd(int start) {
    final next = text.indexOf('\n', start);
    return next < 0 ? text.length : next;
  }

  int _cut(int start, int end) {
    final cut = start + 4096;
    if (cut >= end) return end;
    final unit = text.codeUnitAt(cut - 1);
    return unit >= 0xd800 && unit <= 0xdbff ? cut - 1 : cut;
  }

  @override
  int get length => _length;
  @override
  set length(int value) => throw UnsupportedError('Read only');
  @override
  void operator []=(int index, SourceSegment value) =>
      throw UnsupportedError('Read only');

  @override
  SourceSegment operator [](int index) {
    RangeError.checkValidIndex(index, this);
    final block = _blocks[index ~/ _stride];
    var start = block.start, end = block.end, line = block.line;
    for (var i = index % _stride; i > 0; i--) {
      start = _cut(start, end);
      if (start == end) {
        start++;
        end = _lineEnd(start);
        line++;
      }
    }
    return SourceSegment(start, _cut(start, end), line);
  }
}

int rowForOffset(List<SourceSegment> rows, int offset) {
  var low = 0, high = rows.length;
  while (low < high) {
    final mid = (low + high) ~/ 2;
    if (rows[mid].start <= offset) {
      low = mid + 1;
    } else {
      high = mid;
    }
  }
  return low == 0 ? 0 : low - 1;
}
