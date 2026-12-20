import 'package:flutter/foundation.dart';

import '../repositories/document_repository.dart';
import '../services/paged_file.dart';
import '../utils/source_segments.dart';

/// Independent from the editable buffer so a page can never be saved as a file.
class PagedDocumentController extends ChangeNotifier {
  PagedDocumentController(this.source, this._page);
  final PagedFile source;
  String _page;
  late String text = _page;
  String? _query;
  int index = 0;
  late var segments = splitSource(text);

  List<PageMatch> _hits = [];
  bool truncated = false;
  int current = -1;
  int get total => _hits.length;
  PageMatch? get selection => current < 0 ? null : _hits[current];
  bool busy = false;
  double? progress;
  Object? error;
  int _revision = 0;

  void resetSearch() {
    _revision++;
    _hits = [];
    _query = null;
    if (current >= 0) {
      text = _page;
      segments = splitSource(_page);
    }
    truncated = false;
    current = -1;
    progress = null;
    busy = false;
    error = null;
    notifyListeners();
  }

  Future<String?> loadFull(DocumentRepository files) async {
    if (busy) return null;
    final revision = ++_revision;
    busy = true;
    error = null;
    progress = 0;
    notifyListeners();
    try {
      final content = await files.readFull(
        source.file,
        expected: source.length,
        onProgress: (bytes) {
          if (revision != _revision) return false;
          final fraction = bytes / source.length;
          if (fraction - progress! >= .02) {
            progress = fraction;
            notifyListeners();
          }
          return revision == _revision;
        },
      );
      return revision == _revision ? content : null;
    } catch (e) {
      if (revision == _revision) error = e;
      return null;
    } finally {
      if (revision == _revision) {
        busy = false;
        progress = null;
        notifyListeners();
      }
    }
  }

  Future<void> goTo(int page) async {
    resetSearch();
    await _navigate(page: page);
  }

  Future<void> find(String query, int direction) async {
    if (_query != query) resetSearch();
    if (busy || query.isEmpty) return;
    _query = query;
    await _navigate(query: query, direction: direction);
  }

  Future<void> _navigate({int? page, String? query, int direction = 1}) async {
    final revision = ++_revision;
    busy = true;
    error = null;
    notifyListeners();
    try {
      var target = -1;
      if (query != null) {
        if (_hits.isEmpty) {
          final found = await source.search(
            query,
            cancelled: () => revision != _revision,
            progress: (done) {
              if (progress != null && done / source.count - progress! < .02) {
                return;
              }
              progress = done / source.count;
              notifyListeners();
            },
          );
          if (revision != _revision) return;
          truncated = found.length > PagedFile.maxMatches;
          _hits = found.take(PagedFile.maxMatches).toList();
          if (_hits.isEmpty) return;
        }
        target = current < 0
            ? (direction > 0 ? 0 : total - 1)
            : (current + direction) % total;
        page = _hits[target].page;
      }
      final next = page!;
      final content = next == index ? _page : await source.read(next);
      var overlap = '';
      if (revision != _revision) return;
      if (target >= 0 &&
          _hits[target].end > content.length &&
          next + 1 < source.count) {
        final following = await source.read(next + 1);
        if (revision != _revision) return;
        overlap = following.substring(0, _hits[target].end - content.length);
      }
      current = target;
      index = next;
      _page = content;
      text = overlap.isEmpty ? content : content + overlap;
      // Put matches on very long lines within view, even in minified JSON.
      segments = splitSource(text, reveal: selection?.start);
    } catch (e) {
      if (revision == _revision) error = e;
    } finally {
      if (revision == _revision) {
        busy = false;
        progress = null;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _revision++;
    super.dispose();
  }
}
