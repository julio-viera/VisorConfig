import 'dart:math' as math;

/// A piece references a range in an immutable buffer. Splits share both
/// the buffer and its newline index. All offsets are UTF-16 code units.
class _Piece {
  _Piece(this.buffer, this.starts, this.start, this.end);
  final String buffer;
  final List<int> starts;
  final int start, end;
  int get length => end - start;

  int _upper(int offset) {
    var low = 0, high = starts.length;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (starts[mid] <= offset) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  late final first = _upper(start);
  late final breaks = _upper(end) - first;
  _Piece slice(int a, int b) => _Piece(buffer, starts, start + a, start + b);
}

List<int> indexLines(String text) {
  final starts = [0];
  if (text.contains('\r')) {
    for (final match in RegExp(r'\r\n?|\n').allMatches(text)) {
      starts.add(match.end);
    }
  } else {
    for (var i = text.indexOf('\n'); i >= 0; i = text.indexOf('\n', i + 1)) {
      starts.add(i + 1);
    }
  }
  return starts;
}

/// Edits are whole line ranges from re_editor, never half a CRLF.
class PieceTable {
  PieceTable(String initial, List<int> starts)
    : _pieces = [_Piece(initial, starts, 0, initial.length)],
      _snapshot = initial,
      length = initial.length;

  List<_Piece> _pieces;
  int length;
  String? _snapshot;
  bool get hasSnapshot => _snapshot != null;
  int get lineCount => 1 + _pieces.fold<int>(0, (sum, p) => sum + p.breaks);

  int lineStart(int line) {
    if (line == 0) return 0;
    var offset = 0, remaining = line;
    for (final p in _pieces) {
      if (remaining <= p.breaks) {
        return offset + p.starts[p.first + remaining - 1] - p.start;
      }
      remaining -= p.breaks;
      offset += p.length;
    }
    throw RangeError.index(line, this, 'line', null, lineCount);
  }

  Iterable<_Piece> _range(int start, int end) sync* {
    for (final p in _pieces) {
      if (end <= 0) return;
      if (start < p.length) {
        yield start <= 0 && end >= p.length
            ? p
            : p.slice(math.max(0, start), math.min(end, p.length));
      }
      start -= p.length;
      end -= p.length;
    }
  }

  void replace(int start, int end, String insertion) {
    RangeError.checkValidRange(start, end, length);
    _pieces = [
      ..._range(0, start),
      if (insertion.isNotEmpty)
        _Piece(insertion, indexLines(insertion), 0, insertion.length),
      ..._range(end, length),
    ];
    length += insertion.length - (end - start);
    _snapshot = null;
  }

  String slice(int start, int end) =>
      _range(start, end).map((p) => p.buffer.substring(p.start, p.end)).join();

  String get text => _snapshot ??= slice(0, length);

  bool matches(String saved) {
    if (length != saved.length) return false;
    if (_snapshot != null) return _snapshot == saved;
    var offset = 0;
    for (final p in _pieces) {
      if (!identical(saved, p.buffer) || p.start != offset) {
        for (var i = 0; i < p.length; i++) {
          if (saved.codeUnitAt(offset + i) !=
              p.buffer.codeUnitAt(p.start + i)) {
            return false;
          }
        }
      }
      offset += p.length;
    }
    return true;
  }
}
