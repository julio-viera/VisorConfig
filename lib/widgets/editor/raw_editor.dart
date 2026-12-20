import 'dart:ui' show BoxWidthStyle;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../controllers/editor_document_controller.dart';
import 'large_text_editor.dart';
import '../../models/config_format.dart';
import '../../themes/app_typography.dart';
import '../../themes/code_palette.dart';
import '../../themes/editor_text_metrics.dart';

export '../../themes/editor_text_metrics.dart' show defaultEditorFontSize;

import 'dart:math' as math;

/// Long documents use a lazy list; structured editing stays available.
class RawEditor extends StatelessWidget {
  const RawEditor({
    super.key,
    required this.document,
    required this.hint,
    required this.largeNotice,
    this.onEditSegment,
    this.indentWithTabs = false,
    this.showWhitespace = false,
    this.showMinimap = false,
  });
  final EditorDocumentController document;
  final String hint, largeNotice;
  final void Function(int start, int end)? onEditSegment;
  final bool indentWithTabs, showWhitespace, showMinimap;

  void insertIndentation({bool newline = false}) {
    final editor = document.editor;
    final value = editor.value;
    final selection = value.selection;
    if (!selection.isValid || selection.end > value.text.length) return;

    final isYaml = document.format == ConfigFormat.yaml;
    final useTabs = indentWithTabs && !isYaml;
    final unit = useTabs ? '\t' : '  ';
    var insertion = unit;
    var trailing = '';
    if (newline) {
      final start = selection.start;
      final lineStart = start == 0
          ? 0
          : value.text.lastIndexOf('\n', start - 1) + 1;
      final prefix = value.text.substring(lineStart, start);
      final leadingWhitespace = RegExp(r'^[ \t]*').stringMatch(prefix)!;
      final spaces = leadingWhitespace.replaceAll('\t', '  ');
      final indent = useTabs ? spaces.replaceAll('  ', '\t') : spaces;
      final betweenBraces =
          selection.isCollapsed &&
          prefix.endsWith('{') &&
          start < value.text.length &&
          value.text[start] == '}';
      final yamlMapping =
          isYaml &&
          RegExp(r'^(?!#).+:[ \t]*$').hasMatch(prefix.trimLeft()) &&
          (start == value.text.length || '\r\n'.contains(value.text[start]));
      insertion = betweenBraces || yamlMapping ? '\n$indent$unit' : '\n$indent';
      if (betweenBraces) {
        trailing = '\n${isYaml ? indent : leadingWhitespace}';
      }
    }
    editor.value = TextEditingValue(
      text: value.text.replaceRange(
        selection.start,
        selection.end,
        insertion + trailing,
      ),
      selection: TextSelection.collapsed(
        offset: selection.start + insertion.length,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: CodePalette.of(context).background,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: document.useLineEditor
              ? LargeTextEditor(key: ObjectKey(document), document: document)
              : Scrollbar(
                  controller: document.rawScroll,
                  thumbVisibility: true,
                  notificationPredicate: (event) =>
                      event.metrics.axis == Axis.vertical,
                  child: ScrollConfiguration(
                    behavior: ScrollConfiguration.of(context)
                        .copyWith(scrollbars: false),
                    child: buildEditor(context),
                  ),
                ),
        ),
        if (showMinimap) _Minimap(document),
      ],
    ),
  );

  Widget buildEditor(BuildContext context) {
    final palette = CodePalette.of(context);
    final errorLine = document.parseErrorLine;
    final text = document.rawText;
    final scale =
        MediaQuery.textScalerOf(context).scale(defaultEditorFontSize) /
        defaultEditorFontSize;
    final metrics = EditorTextMetrics(context);
    final lineHeight = metrics.lineHeight;
    if (document.paginated || text.length > 1000000) {
      final segments = document.sourceSegments;
      return Column(
        children: [
          Padding(padding: const EdgeInsets.all(8), child: Text(largeNotice)),
          Expanded(
            child: ListView.builder(
              controller: document.rawScroll,
              itemExtent: lineHeight,
              itemCount: segments.length,
              itemBuilder: (_, index) {
                final row = segments[index];
                final selected = document.paged?.selection;
                final highlighted = selected != null
                    ? selected.start < row.end && selected.end > row.start
                    : document.matches.any(
                        (m) => m.start <= row.end && m.end >= row.start,
                      );
                return Row(
                  children: [
                    if (onEditSegment != null)
                      SizedBox(
                        width: 28,
                        height: lineHeight,
                        child: IconButton(
                          key: ValueKey('edit-segment-$index'),
                          padding: EdgeInsets.zero,
                          iconSize: 15,
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => onEditSegment!(row.start, row.end),
                        ),
                      ),
                    SizedBox(
                      width: 64,
                      child: Text(
                        '${row.line}  ',
                        textAlign: TextAlign.right,
                        strutStyle: metrics.strut,
                        style: metrics.style.copyWith(
                          color: row.line == errorLine
                              ? palette.error
                              : palette.muted,
                          fontWeight: row.line == errorLine
                              ? FontWeight.bold
                              : FontWeight.normal,
                          backgroundColor: row.line == errorLine
                              ? palette.errorBackground
                              : palette.gutter,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Container(
                        color: highlighted
                            ? Theme.of(context).colorScheme.tertiaryContainer
                            : null,
                        child: SingleChildScrollView(
                          key: ValueKey((
                            document.paged?.index,
                            index,
                            selected?.start,
                          )),
                          scrollDirection: Axis.horizontal,
                          child: Text.rich(
                            highlighted && selected != null
                                ? TextSpan(
                                    children: [
                                      TextSpan(
                                        text: text.substring(
                                          row.start,
                                          math.max(row.start, selected.start),
                                        ),
                                      ),
                                      TextSpan(
                                        text: text.substring(
                                          math.max(row.start, selected.start),
                                          math.min(row.end, selected.end),
                                        ),
                                        style: const TextStyle(
                                          color: Colors.black,
                                          backgroundColor: Colors.amber,
                                        ),
                                      ),
                                      TextSpan(
                                        text: text.substring(
                                          math.min(row.end, selected.end),
                                          row.end,
                                        ),
                                      ),
                                    ],
                                  )
                                : TextSpan(
                                    text: text.substring(row.start, row.end),
                                  ),
                            strutStyle: metrics.strut,
                            style: metrics.style.copyWith(
                              color: palette.text,
                              fontSize: defaultEditorFontSize,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      );
    }
    final lines = document.lineMetrics;
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 60,
            child: ClipRect(
              child: AnimatedBuilder(
                animation: document.rawScroll,
                builder: (context, _) => CustomPaint(
                  key: const Key('json-line-numbers'),
                  painter: LineNumbersPainter(
                    lines.count,
                    lineHeight,
                    document.rawScroll.hasClients
                        ? document.rawScroll.offset
                        : 0,
                    scale,
                    palette.muted,
                    errorLine: errorLine,
                    errorColor: palette.error,
                    errorBackground: palette.errorBackground,
                    background: palette.gutter,
                    codeStyle: metrics.style,
                    strut: metrics.strut,
                    textScaler: metrics.scaler,
                    firstBaseline: metrics.firstBaseline,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Scrollbar(
              controller: document.horizontalScroll,
              thumbVisibility: true,
              notificationPredicate: (event) =>
                  event.metrics.axis == Axis.horizontal,
              child: SingleChildScrollView(
                controller: document.horizontalScroll,
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: math.max(
                    constraints.maxWidth - 60,
                    lines.longest *
                            AppTypography.columnWidth(
                              context,
                              defaultEditorFontSize,
                            ) +
                        lines.longest * metrics.style.letterSpacing! * scale +
                        48,
                  ),
                  height: constraints.maxHeight,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      12,
                      editorTopPadding,
                      24,
                      24,
                    ),
                    child: Stack(
                      children: [
                        CallbackShortcuts(
                          bindings: {
                            const SingleActivator(LogicalKeyboardKey.tab):
                                insertIndentation,
                            const SingleActivator(
                              LogicalKeyboardKey.enter,
                            ): () =>
                                insertIndentation(newline: true),
                            const SingleActivator(
                              LogicalKeyboardKey.numpadEnter,
                            ): () =>
                                insertIndentation(newline: true),
                          },
                          child: TextField(
                            key: const Key('json-editor'),
                            controller: document.editor,
                            // Whitespace markers need glyph bounds, without
                            // the extra box that fills the rest of a line.
                            selectionWidthStyle: showWhitespace
                                ? BoxWidthStyle.tight
                                : null,
                            inputFormatters: [
                              TextInputFormatter.withFunction((
                                oldValue,
                                newValue,
                              ) {
                                final selection = oldValue.selection;
                                if (!oldValue.composing.isCollapsed ||
                                    !newValue.composing.isCollapsed ||
                                    !selection.isValid ||
                                    !selection.isCollapsed ||
                                    selection.end > oldValue.text.length) {
                                  return newValue;
                                }
                                final offset = selection.start;
                                if (newValue.selection !=
                                        TextSelection.collapsed(
                                          offset: offset + 1,
                                        ) ||
                                    newValue.text !=
                                        oldValue.text.replaceRange(
                                          offset,
                                          offset,
                                          '{',
                                        )) {
                                  return newValue;
                                }
                                return newValue.copyWith(
                                  text: newValue.text.replaceRange(
                                    offset + 1,
                                    offset + 1,
                                    '}',
                                  ),
                                );
                              }),
                            ],
                            focusNode: document.rawFocus,
                            scrollController: document.rawScroll,
                            expands: true,
                            maxLines: null,
                            minLines: null,
                            autocorrect: false,
                            enableSuggestions: false,
                            keyboardType: TextInputType.multiline,
                            style: metrics.style.copyWith(color: palette.text),
                            strutStyle: metrics.strut,
                            decoration: null,
                          ),
                        ),
                        if (showWhitespace)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: Builder(
                                builder: (overlayContext) => CustomPaint(
                                  painter: _WhitespacePainter(
                                    editorContext: context,
                                    overlayContext: overlayContext,
                                    document: document,
                                    color: palette.whitespace,
                                    metrics: metrics,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (text.isEmpty)
                          IgnorePointer(
                            child: Text(
                              hint,
                              style: metrics.style.copyWith(
                                color: palette.muted,
                              ),
                              strutStyle: metrics.strut,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WhitespacePainter extends CustomPainter {
  _WhitespacePainter({
    required this.editorContext,
    required this.overlayContext,
    required this.metrics,
    required this.document,
    required this.color,
  }) : super(repaint: Listenable.merge([document.editor, document.rawScroll]));

  final BuildContext editorContext, overlayContext;
  final EditorTextMetrics metrics;
  final EditorDocumentController document;
  final Color color;
  static final _whitespace = RegExp(r'[ \t]');

  RenderEditable? _findEditable(RenderObject object) {
    if (object is RenderEditable) return object;
    RenderEditable? editable;
    object.visitChildren((child) {
      editable ??= _findEditable(child);
    });
    return editable;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final root = editorContext.findRenderObject();
    final overlay = overlayContext.findRenderObject();
    if (root == null || overlay is! RenderBox) return;
    final editable = _findEditable(root);
    if (editable == null || !editable.hasSize) return;

    final text = document.editor.text;
    final top = editable.localToGlobal(Offset.zero);
    final bottom = editable.localToGlobal(
      Offset(editable.size.width, editable.size.height),
    );
    final start = editable.getPositionForPoint(top).offset;
    final end = editable.getPositionForPoint(bottom).offset;
    // The layout may include composing text or be between editing updates.
    if (start < 0 || end <= start || end > text.length) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final origin = overlay.globalToLocal(top);
    canvas.translate(origin.dx, origin.dy);
    for (final match in _whitespace.allMatches(text.substring(start, end))) {
      final offset = start + match.start;
      final boxes = editable.getBoxesForSelection(
        TextSelection(baseOffset: offset, extentOffset: offset + 1),
      );
      for (final box in boxes) {
        final rect = box.toRect();
        if (text[offset] == ' ') {
          canvas.drawCircle(rect.center, 1, paint);
        } else {
          final width = math.min(5.0, rect.width * .65);
          if (width <= 0) continue;
          final center = rect.center;
          final left = center.dx - width / 2;
          final right = center.dx + width / 2;
          final head = width / 3;
          canvas.drawLine(
            Offset(left, center.dy),
            Offset(right, center.dy),
            paint,
          );
          canvas.drawLine(
            Offset(right - head, center.dy - head),
            Offset(right, center.dy),
            paint,
          );
          canvas.drawLine(
            Offset(right - head, center.dy + head),
            Offset(right, center.dy),
            paint,
          );
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WhitespacePainter oldDelegate) =>
      oldDelegate.document != document ||
      oldDelegate.color != color ||
      oldDelegate.metrics.style != metrics.style ||
      oldDelegate.metrics.scaler != metrics.scaler;
}

class LineNumbersPainter extends CustomPainter {
  LineNumbersPainter(
    this.count,
    this.lineHeight,
    this.offset,
    this.scale,
    this.color, {
    required this.errorLine,
    required this.errorColor,
    required this.errorBackground,
    required this.background,
    this.codeStyle = const TextStyle(fontFamily: 'monospace'),
    this.strut,
    this.textScaler = TextScaler.noScaling,
    this.firstBaseline = 0,
  });
  final TextStyle codeStyle;
  final StrutStyle? strut;
  final TextScaler textScaler;
  final double firstBaseline;
  final int count;
  final double lineHeight, offset, scale;
  final Color color, errorColor, errorBackground, background;
  final int? errorLine;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    final first = math.max(
      0,
      ((offset - editorTopPadding) / lineHeight).floor(),
    );
    final last = math.min(count, first + (size.height / lineHeight).ceil() + 2);
    for (var i = first; i < last; i++) {
      final error = i + 1 == errorLine;
      final top = i * lineHeight + editorTopPadding - offset;
      if (error) {
        canvas.drawRect(
          Rect.fromLTWH(0, top, size.width, lineHeight),
          Paint()..color = errorBackground,
        );
        canvas.drawCircle(
          Offset(8, top + lineHeight / 2),
          3,
          Paint()..color = errorColor,
        );
      }
      final text = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: codeStyle.copyWith(
            fontSize: defaultEditorFontSize,
            height: 1.65,
            color: error ? errorColor : color,
            fontWeight: error ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
        strutStyle: strut,
      )..layout();
      text.paint(
        canvas,
        Offset(
          size.width - text.width - 12,
          top + firstBaseline - text.computeLineMetrics().first.baseline,
        ),
      );
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(covariant LineNumbersPainter oldDelegate) =>
      codeStyle != oldDelegate.codeStyle ||
      strut != oldDelegate.strut ||
      textScaler != oldDelegate.textScaler ||
      firstBaseline != oldDelegate.firstBaseline ||
      lineHeight != oldDelegate.lineHeight ||
      count != oldDelegate.count ||
      offset != oldDelegate.offset ||
      scale != oldDelegate.scale ||
      color != oldDelegate.color ||
      errorLine != oldDelegate.errorLine ||
      errorColor != oldDelegate.errorColor ||
      errorBackground != oldDelegate.errorBackground ||
      background != oldDelegate.background;
}

class _Minimap extends StatelessWidget {
  const _Minimap(this.document);
  final EditorDocumentController document;

  @override
  Widget build(BuildContext context) {
    final scroll = document.rawScroll;
    final palette = CodePalette.of(context);
    return SizedBox(
      width: MediaQuery.sizeOf(context).width < 600 ? 38 : 80,
      child: LayoutBuilder(
        builder: (context, constraints) {
          void seek(double y) {
            if (!scroll.hasClients || constraints.maxHeight <= 0) return;
            final position = scroll.position;
            final total = position.maxScrollExtent + position.viewportDimension;
            final offset =
                y / constraints.maxHeight * total -
                position.viewportDimension / 2;
            scroll.jumpTo(offset.clamp(0.0, position.maxScrollExtent));
          }

          return MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              key: const Key('editor-minimap'),
              onTapDown: (event) => seek(event.localPosition.dy),
              onVerticalDragUpdate: (event) => seek(event.localPosition.dy),
              child: ColoredBox(
                color: palette.gutter,
                child: CustomPaint(
                  painter: _MinimapPainter(
                    document,
                    palette.muted,
                    Theme.of(context).colorScheme.primary,
                  ),
                  size: Size.infinite,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MinimapPainter extends CustomPainter {
  _MinimapPainter(this.document, this.ink, this.accent)
    : super(repaint: document.rawScroll);
  final EditorDocumentController document;
  final Color ink, accent;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final buffer = document.editor.pieces;
    final text = buffer == null ? document.rawText : '';
    final large = document.paginated || text.length > 1000000;
    final segments = large ? document.sourceSegments : null;
    final count =
        buffer?.lineCount ?? segments?.length ?? document.lineMetrics.count;
    final step = size.height / count;
    final paint = Paint()..color = ink.withValues(alpha: .65);
    // Sample at most one row per pixel, including for very large documents.
    final rows = math.min(count, size.height.ceil());
    final width = (size.width - 6) / 100;
    for (var i = 0; i < rows; i++) {
      final index = i * count ~/ rows;
      final start =
          buffer?.lineStart(index) ??
          segments?[index].start ??
          document.lineStarts[index];
      final end = buffer != null
          ? (index + 1 < count
                ? buffer.lineStart(index + 1) - 1
                : buffer.length)
          : segments?[index].end ??
                (index + 1 < count
                    ? document.lineStarts[index + 1] - 1
                    : text.length);
      var left = start;
      final limit = math.min(start + 100, end);
      final sample = buffer?.slice(start, limit);
      while (left < limit &&
          (sample?.codeUnitAt(left - start) ?? text.codeUnitAt(left)) <= 32) {
        left++;
      }
      if (left == limit) continue;
      canvas.drawRect(
        Rect.fromLTWH(
          3 + (left - start) * width,
          index * step,
          (limit - left) * width,
          math.min(2.0, size.height / rows),
        ),
        paint,
      );
    }
    final scroll = document.rawScroll;
    if (!scroll.hasClients || !scroll.position.hasContentDimensions) return;
    final position = scroll.position;
    final total = position.maxScrollExtent + position.viewportDimension;
    if (total <= 0) return;
    final height = math.min(
      size.height,
      math.max(4.0, size.height * position.viewportDimension / total),
    );
    final top = (position.pixels / total * size.height).clamp(
      0.0,
      size.height - height,
    );
    canvas.drawRect(
      Rect.fromLTWH(0, top, size.width, height),
      paint..color = accent.withValues(alpha: .2),
    );
  }

  @override
  bool shouldRepaint(_MinimapPainter oldDelegate) => true;
}
