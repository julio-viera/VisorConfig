import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import '../../controllers/editor_document_controller.dart';
import '../../themes/code_palette.dart';
import '../../models/piece_table.dart';
import '../../themes/editor_text_metrics.dart';

/// Only visible paragraphs go through Flutter's text layout. The document
/// remains the source of truth for saving, search and structured edits.
class LargeTextEditor extends StatefulWidget {
  const LargeTextEditor({super.key, required this.document});
  final EditorDocumentController document;

  @override
  State<LargeTextEditor> createState() => _LargeTextEditorState();
}

class _LargeTextEditorState extends State<LargeTextEditor> {
  EditorDocumentController get doc => widget.document;
  late final scroll = CodeScrollController(
    verticalScroller: doc.rawScroll,
    horizontalScroller: doc.horizontalScroll,
  );
  late final CodeLineEditingController code;
  late CodeLines lines;
  late String source;
  PieceTable? pending;
  bool syncing = false;

  @override
  void initState() {
    super.initState();
    source = doc.editor.text;
    code = CodeLineEditingController.fromText(
      source,
      CodeLineOptions(lineBreak: _lineBreak(source)),
    );
    lines = code.codeLines;
    code.addListener(_write);
    doc.editor.addListener(_read);
    final saved = doc.lineSelection;
    if (saved == null) {
      _read(reveal: false);
    } else {
      lastSelection = doc.editor.selection;
      code.selection = saved;
    }
  }

  TextLineBreak _lineBreak(String text) {
    final index = text.indexOf(RegExp(r'[\r\n]'));
    if (index < 0 || text.codeUnitAt(index) == 10) return TextLineBreak.lf;
    return text.startsWith('\r\n', index)
        ? TextLineBreak.crlf
        : TextLineBreak.cr;
  }

  // re_editor uses copy-on-write segments. Keep the unchanged prefix and
  // suffix verbatim, including mixed newlines outside the edited range.
  void _replaceLines(CodeLines before, CodeLines after) {
    final previous = before.segments, next = after.segments;
    var first = 0, start = 0;
    while (first < previous.length &&
        first < next.length &&
        identical(previous[first].codeLines, next[first].codeLines)) {
      start += previous[first++].length;
    }
    var oldEnd = previous.length, newEnd = next.length, suffix = 0;
    while (oldEnd > first &&
        newEnd > first &&
        identical(previous[oldEnd - 1].codeLines, next[newEnd - 1].codeLines)) {
      suffix += previous[--oldEnd].length;
      newEnd--;
    }
    final oldRows = previous
        .getRange(first, oldEnd)
        .expand((s) => s.codeLines)
        .toList();
    final newRows = next
        .getRange(first, newEnd)
        .expand((s) => s.codeLines)
        .toList();
    var left = 0, right = oldRows.length, end = newRows.length;
    while (left < right &&
        left < end &&
        oldRows[left].text == newRows[left].text) {
      left++;
    }
    while (right > left &&
        end > left &&
        oldRows[right - 1].text == newRows[end - 1].text) {
      right--;
      end--;
      suffix++;
    }
    if (left == right && left == end) return;
    final hasLongLine = newRows
        .getRange(left, end)
        .any(
          (line) => line.text.length > EditorDocumentController.maxLineLength,
        );
    final lineStart = doc.lineBuffer.lineStart;
    void replace(int start, int end, String text) {
      pending = doc.lineBuffer;
      doc.applyLineEdit(start, end, text, hasLongLine: hasLongLine);
    }

    final from = start + left;
    final to = start + right;
    final separator = code.options.lineBreak.value;
    final middle = newRows
        .getRange(left, end)
        .map((row) => row.text)
        .join(separator);
    // Replacing existing lines leaves both surrounding separators intact.
    if (from < to && left < end) {
      final tail = lineStart(to - 1) + oldRows[right - 1].text.length;
      return replace(lineStart(from), tail, middle);
    }
    if (suffix > 0) {
      return replace(
        lineStart(from),
        lineStart(to),
        end == left ? '' : '$middle$separator',
      );
    }
    if (from == 0) return replace(0, doc.editor.textLength, middle);
    final offset = lineStart(from - 1) + before[from - 1].text.length;
    return replace(
      offset,
      doc.editor.textLength,
      end == left ? '' : '$separator$middle',
    );
  }

  void _write() {
    if (syncing || doc.closed) return;
    final unchanged = identical(lines, code.codeLines);
    // re_editor collapses the selection on mobile when focus leaves the tab.
    if (unchanged &&
        !doc.rawFocus.hasFocus &&
        code.selection.isCollapsed &&
        doc.lineSelection?.isCollapsed == false) {
      return;
    }
    doc.lineSelection = code.selection;
    if (unchanged) return;
    syncing = true;
    try {
      _replaceLines(lines, code.codeLines);
      lines = code.codeLines;
      lastSelection = null;
    } finally {
      syncing = false;
    }
  }

  CodeLinePosition _position(int offset) {
    final low = doc.lineAt(offset);
    final starts = doc.lineStarts;
    return CodeLinePosition(
      index: low,
      offset: (offset - starts[low]).clamp(0, lines[low].text.length),
    );
  }

  TextSelection? lastSelection;
  void _read({bool reveal = true}) {
    if (syncing || doc.closed) return;
    syncing = true;
    try {
      if (doc.editor.pieces != null) return;
      final previous = pending?.text ?? source;
      pending = null;
      if (previous != doc.editor.text) {
        code.text = doc.editor.text;
        lines = code.codeLines;
      }
      source = doc.editor.text;
      final selection = doc.editor.selection;
      if (lastSelection == selection) return;
      lastSelection = selection;
      if (!selection.isValid) return;
      final start = _position(selection.start);
      final end = _position(selection.end);
      code.selection = CodeLineSelection(
        baseIndex: start.index,
        baseOffset: start.offset,
        extentIndex: end.index,
        extentOffset: end.offset,
      );
      doc.lineSelection = code.selection;
      if (!reveal) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && lastSelection == selection) scroll.makeVisible(start);
      });
    } finally {
      syncing = false;
    }
  }

  @override
  void dispose() {
    doc.editor.removeListener(_read);
    code.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = CodePalette.of(context);
    final metrics = EditorTextMetrics(context);
    final error = doc.parseErrorLine;
    return CodeEditor(
      key: const Key('json-editor'),
      controller: code,
      scrollController: scroll,
      focusNode: doc.rawFocus,
      shortcutsActivatorsBuilder: const _WorkspaceShortcuts(),
      chunkAnalyzer: const NonCodeChunkAnalyzer(),
      wordWrap: false,
      style: CodeEditorStyle(
        fontFamily: metrics.style.fontFamily,
        fontFamilyFallback: metrics.style.fontFamilyFallback,
        fontSize: metrics.scaler.scale(defaultEditorFontSize),
        fontHeight: metrics.style.height,
        textColor: palette.text,
        backgroundColor: palette.background,
        cursorColor: palette.text,
        selectionColor: Theme.of(context).colorScheme.primary
            .withValues(alpha: .3),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      indicatorBuilder: (context, controller, chunks, notifier) =>
          DefaultCodeLineNumber(
            key: ValueKey(error),
            controller: controller,
            notifier: notifier,
            minNumberCount: 7,
            textStyle: metrics.style.copyWith(color: palette.muted),
            focusedTextStyle: metrics.style.copyWith(color: palette.text),
            customLineIndex2Text: (index) =>
                index + 1 == error ? '! $error' : '${index + 1}',
          ),
    );
  }
}

class _WorkspaceShortcuts extends DefaultCodeShortcutsActivatorsBuilder {
  const _WorkspaceShortcuts();

  @override
  List<ShortcutActivator>? build(CodeShortcutType type) =>
      type == CodeShortcutType.find ? null : super.build(type);
}
