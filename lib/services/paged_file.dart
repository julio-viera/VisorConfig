import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';

typedef PageMatch = ({int page, int start, int end});

/// Byte-addressed UTF-8 pages. Opening or seeking never scans earlier lines.
class PagedFile {
  PagedFile(this.file, this.length);

  static const pageSize = 256 * 1024;
  static const maxMatches = 10000;
  final XFile file;
  final int length;
  int get count => (length + pageSize - 1) ~/ pageSize;

  Future<String> read(int index) => _pages(index, index + 1).single;

  // A boundary inside a UTF-8 character moves forward to the next character.
  // Keep three bytes of lookahead between pages, including on random seeks.
  Stream<String> _pages(int first, int limit) async* {
    RangeError.checkValidRange(first, limit, count);
    final start = first * pageSize;
    final end = math.min(length, limit * pageSize + 3);
    final buffer = Uint8List(pageSize + 3);
    var used = 0, index = first, received = start;
    await for (final chunk in file.openRead(start, end)) {
      received += chunk.length;
      if (received > end) {
        throw FileSystemException('Invalid read range', file.path);
      }
      var cursor = 0;
      while (cursor < chunk.length) {
        final n = math.min(buffer.length - used, chunk.length - cursor);
        buffer.setRange(used, used + n, chunk, cursor);
        cursor += n;
        used += n;
        if (used == buffer.length) {
          yield _decode(buffer, used, index++);
          buffer.setRange(0, 3, buffer, pageSize);
          used = 3;
        }
      }
    }
    if (received != end) {
      throw FileSystemException('Unexpected end of file', file.path);
    }
    while (index < limit) {
      yield _decode(buffer, used, index++);
      if (used <= pageSize) break;
      buffer.setRange(0, used - pageSize, buffer, pageSize);
      used -= pageSize;
    }
  }

  String _decode(Uint8List bytes, int used, int index) {
    int boundary(int offset) {
      while (offset < used && (bytes[offset] & 0xc0) == 0x80) {
        offset++;
      }
      return offset;
    }

    final start = index == 0 ? 0 : boundary(0);
    final end = boundary(math.min(pageSize, used));
    // Utf8Decoder removes a BOM. Preserve U+FEFF inside the document.
    final embeddedBom =
        index > 0 &&
        end - start >= 3 &&
        bytes[start] == 0xef &&
        bytes[start + 1] == 0xbb &&
        bytes[start + 2] == 0xbf;
    final text = utf8.decoder.convert(bytes, start, end);
    return embeddedBom ? '\ufeff$text' : text;
  }

  /// Scan a single stream, keeping only offsets and the preceding page's tail.
  Future<List<PageMatch>> search(
    String query, {
    required bool Function() cancelled,
    required void Function(int) progress,
  }) async {
    if (query.isEmpty) return [];
    final pattern = RegExp(RegExp.escape(query), caseSensitive: false);
    final matches = <PageMatch>[];
    var tail = '', index = 0, previousLength = 0;
    await for (final page in _pages(0, count)) {
      if (cancelled()) return [];
      final text = tail + page;
      var next = 0;
      for (final match in pattern.allMatches(text)) {
        final start = match.start - tail.length;
        final offset = start < 0 ? previousLength + start : start;
        matches.add((
          page: start < 0 ? index - 1 : index,
          start: offset,
          end: offset + query.length,
        ));
        if (matches.length > maxMatches) return matches;
        next = match.end;
      }
      tail = text.substring(math.max(next, text.length - query.length + 1));
      previousLength = page.length;
      progress(++index);
      if (cancelled()) return [];
      // Yield even when a provider supplies the entire file in a single event.
      if (index % 8 == 0) await Future<void>.delayed(Duration.zero);
    }
    return matches;
  }
}
