import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visor_config/widgets/graph/graph_view.dart';

import 'package:re_editor/re_editor.dart';

import 'widget_helpers.dart';

final _search = find.byKey(const Key('document-search'));
final _dialogField = find.descendant(
  of: find.byType(AlertDialog),
  matching: find.byType(TextField),
);

Future<void> _enter(WidgetTester tester) async {
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle();
  expect(tester.document.searchFocus.hasFocus, isTrue);
}

void main() {
  for (final large in [false, true]) {
    testWidgets(
      'Tab restores caret and selection in ${large ? 'virtual' : 'regular'} editor',
      (tester) async {
        final line = '${' ' * 100}\n';
        await tester.openDocument('[\n${line * (large ? 10000 : 2)}1]');
        final d = tester.document;
        CodeLineEditingController code() =>
            tester.widget<CodeEditor>(find.byType(CodeEditor)).controller!;
        d.rawFocus.requestFocus();
        await tester.pumpAndSettle();
        for (final offset in [10, 3]) {
          final selection = TextSelection(
            baseOffset: 12,
            extentOffset: offset + 2,
          );
          final largeSelection = CodeLineSelection(
            baseIndex: 1,
            baseOffset: 10,
            extentIndex: 1,
            extentOffset: offset,
          );
          if (large) {
            code().selection = largeSelection;
          } else {
            d.editor.selection = selection;
          }
          await tester.pumpAndSettle();
          if (offset == 10) {
            await tester.tool('New · Ctrl+N');
            await tester.waitForDocument();
          } else {
            await tester.tapAndSettle(find.text('Untitled 1'));
          }
          await tester.tapAndSettle(find.text('● example.json'));
          expect(tester.document, same(d));
          expect(d.rawFocus.hasFocus, isTrue);
          if (large) {
            expect(code().selection, largeSelection);
          } else {
            expect(d.editor.selection, selection);
          }
        }
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  for (final view in ['Raw', 'Large', 'Tree', 'Table']) {
    testWidgets('$view restores scroll independently across tab switches', (
      tester,
    ) async {
      final rows = List.generate(
        150,
        (i) => {'id': i, 'value': 'x' * 120, 'a': 1, 'b': 2, 'c': 3},
      );
      final wideLine = '${' ' * 150}\n';
      final source = view == 'Large'
          ? '[\n${wideLine * 7000}1]'
          : const JsonEncoder.withIndent('  ').convert(rows);
      await tester.openDocument(source);
      final first = tester.document;
      if (view == 'Tree' || view == 'Table') await tester.tool(view);
      final vertical = switch (view) {
        'Tree' => first.scroll,
        'Table' => first.tableScroll,
        _ => first.rawScroll,
      };
      final horizontal = switch (view) {
        'Tree' => null,
        'Table' => first.tableHorizontalScroll,
        _ => first.horizontalScroll,
      };
      if (view == 'Raw' || view == 'Large') {
        first.editor.selection = const TextSelection.collapsed(offset: 1);
        await tester.pumpAndSettle();
      }
      vertical.jumpTo(650);
      horizontal?.jumpTo(120);
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.waitForDocument();
      expect(tester.document.rawScroll.offset, 0);
      await tester.tapAndSettle(find.text('● example.json'));
      expect(tester.document, same(first));
      expect(vertical.offset, closeTo(650, .1));
      if (horizontal != null) {
        expect(horizontal.offset, closeTo(120, .1));
      }
    });
  }

  testWidgets(
    'Large editor supports multiline selection, undo and real error locations',
    (tester) async {
      final body = '${' ' * 100}\n' * 10000;
      final text = '[\r\n1,\r\n2,\r\n${body}3]';
      await tester.openDocument(text, minimap: true);
      final d = tester.document;
      final code = tester
          .widget<CodeEditor>(find.byType(CodeEditor))
          .controller!;
      code.replaceSelection(
        '4,\n5,',
        const CodeLineSelection(
          baseIndex: 1,
          baseOffset: 0,
          extentIndex: 2,
          extentOffset: 2,
        ),
      );
      await tester.pump();
      expect(d.editor.pieces!.hasSnapshot, isFalse);
      expect(d.dirty, isTrue);
      expect(d.editor.textLength, text.length);
      await tester.waitForDocument();
      expect(d.editor.pieces, isNull);
      expect(d.editor.text == '[\r\n4,\r\n5,\r\n${body}3]', isTrue);
      code.undo();
      expect(d.editor.text == text, isTrue);
      code.redo();
      expect(d.editor.text.startsWith('[\r\n4,\r\n5,'), isTrue);
      code.replaceSelection(
        '!',
        const CodeLineSelection.collapsed(index: 10003, offset: 0),
      );
      await tester.waitForDocument();
      expect(d.parseErrorLine, 10004);
      expect(find.textContaining('Line 10004, column 1'), findsOneWidget);
      code.undo();
      await tester.waitForDocument();
      expect(d.result!.valid, isTrue);
      d.rawFocus.requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(d.searchFocus.hasFocus, isTrue);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Resource limits do not mark a line as invalid', (tester) async {
    await tester.openDocument('[]');
    final d = tester.document;
    d.editor.text = '${'[' * 300}0${']' * 300}';
    await tester.waitForDocument();
    expect(d.result!.error, contains('limit'));
    expect(d.parseErrorLine, isNull);
    expect(
      find.text('Document exceeds the depth or node limit'),
      findsOneWidget,
    );
  });

  for (final view in ['Tree', 'Table', 'Graph']) {
    testWidgets('Enter reveals distant $view matches and wraps to the first', (
      tester,
    ) async {
      final rows = List.generate(
        35,
        (i) => {'name': i == 0 || i == 34 ? 'hit' : 'other'},
      );
      await tester.openDocument(jsonEncode(rows));
      await tester.tool(view);
      await tester.enterText(_search, 'hit');
      await tester.waitForWidget(find.text('1/2'));
      await _enter(tester);
      expect(find.text('2/2'), findsOneWidget);
      final d = tester.document;
      expect(d.editor.selection.start, d.editor.text.lastIndexOf('hit'));
      if (view == 'Graph') {
        final graph = tester.widget<GraphViewport>(find.byType(GraphViewport));
        expect(graph.activeMatch, r'$[34]["name"]');
        final center = graph.layout.boxes[graph.activeMatch]!.center;
        final viewport = tester.getSize(find.byType(InteractiveViewer));
        expect(
          graph.controller.toScene(viewport.center(Offset.zero)).dx,
          closeTo(center.dx, 0.1),
        );
        expect(
          graph.controller.toScene(viewport.center(Offset.zero)).dy,
          closeTo(center.dy, 0.1),
        );
      } else {
        expect(
          (view == 'Tree' ? d.scroll : d.tableScroll).offset,
          greaterThan(0),
        );
        expect(find.textContaining('"hit"'), findsOneWidget);
      }
      await _enter(tester);
      expect(find.text('1/2'), findsOneWidget);
      expect(d.editor.selection.start, d.editor.text.indexOf('hit'));
      await tester.tool('Previous');
      expect(find.text('2/2'), findsOneWidget);
      await tester.tool('Next');
      expect(find.text('1/2'), findsOneWidget);
    });
  }

  testWidgets(
    'Invalid JSONPath recovers and tab switches preserve the query and current match',
    (tester) async {
      await tester.openDocument('{"items":[1,2]}');
      await tester.tool('Search with JSONPath');
      await tester.enterText(_search, r'$[');
      await tester.waitForWidget(find.text('Invalid JSONPath'));
      expect(tester.document.matches, isEmpty);
      await _enter(tester);
      expect(find.text('0/0'), findsOneWidget);
      await tester.enterText(_search, r'$.items[*]');
      await tester.waitForWidget(find.text('1/2'));
      await _enter(tester);
      expect(find.text('Invalid JSONPath'), findsNothing);
      final original = tester.document;
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.waitForDocument();
      expect(tester.document.search.text, isEmpty);
      expect(tester.document.jsonPath, isFalse);
      await tester.tapAndSettle(find.text('● example.json'));
      expect(tester.document, same(original));
      expect(tester.document.search.text, r'$.items[*]');
      expect(find.text('2/2'), findsOneWidget);
      await tester.enterText(_search, r'$.missing');
      // Empty matches are also the intermediate state during the debounce.
      var finished = false;
      void completed() => finished = true;
      original.addListener(completed);
      await tester.pumpUntil(() => finished, 'JSONPath query completion');
      original.removeListener(completed);
      await _enter(tester);
      expect(find.text('0/0'), findsOneWidget);
      expect(tester.document.searchError, isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Large editable document supports minimap drag and match navigation',
    (tester) async {
      final text = '["target",\n${(' ' * 100 + '\n') * 10000}"target"]';
      await tester.openDocument(text, minimap: true);
      final code = tester
          .widget<CodeEditor>(find.byType(CodeEditor))
          .controller!;
      final map = find.byKey(const Key('editor-minimap'));
      final scroll = tester.document.rawScroll;
      final rect = tester.getRect(map);
      final drag = await tester.startGesture(
        rect.topCenter + const Offset(0, 5),
      );
      await drag.moveBy(const Offset(0, 30));
      await drag.moveTo(rect.bottomCenter - const Offset(0, 10));
      await drag.up();
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(scroll.position.maxScrollExtent * .8));
      await tester.tapAt(rect.topCenter + const Offset(0, 3));
      await tester.pumpAndSettle();
      expect(scroll.offset, lessThan(scroll.position.maxScrollExtent * .1));
      await tester.enterText(_search, 'target');
      await tester.waitForWidget(find.text('1/2'));
      await _enter(tester);
      expect(scroll.offset, scroll.position.maxScrollExtent);
      expect(code.selection.baseIndex, 10001);
      expect(code.selectedText, 'target');
      await _enter(tester);
      expect(scroll.offset, 0);
    },
  );

  testWidgets('Tree depth menu, expansion, clipboard and node editing', (
    tester,
  ) async {
    await tester.openDocument('{"parent":{"leaf":123}}');
    await tester.tool('Tree');
    await tester.tapAndSettle(find.text('Collapse all'));
    expect(find.textContaining('parent'), findsNothing);
    await tester.tapAndSettle(find.byIcon(Icons.chevron_right).last);
    expect(find.textContaining('parent'), findsOneWidget);
    await tester.tapAndSettle(find.byIcon(Icons.expand_more).last);
    expect(find.textContaining('parent'), findsNothing);
    await tester.tapAndSettle(find.text('Expand…'));
    await tester.tapAndSettle(find.text('Expand depth 2'));
    expect(find.text('leaf   123'), findsOneWidget);
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add(call.arguments['text'] as String);
        }
        return null;
      },
    );
    for (final label in ['Copy path', 'Copy value']) {
      await tester.tapAndSettle(find.byType(PopupMenuButton<String>).last);
      await tester.tapAndSettle(find.text(label));
    }
    expect(copied, [r'$["parent"]["leaf"]', '123']);
    await tester.tapAndSettle(find.byTooltip('Edit').last);
    await tester.enterText(_dialogField, '456');
    await tester.tapAndSettle(find.text('Apply'));
    await tester.waitForDocument();
    expect(find.text('leaf   456'), findsOneWidget);
  });

  testWidgets('Table switches nested arrays and reports incompatible JSON', (
    tester,
  ) async {
    await tester.openDocument('{"a":[{"x":1}],"b":[{"y":2}]}');
    await tester.tool('Table');
    expect(find.text('x'), findsOneWidget);
    await tester.tapAndSettle(find.byType(DropdownButton<String>));
    await tester.tapAndSettle(find.text(r'$["b"]').last);
    expect(find.text('y'), findsOneWidget);
    expect(find.text('x'), findsNothing);
    await tester.tool('Raw');
    await tester.enterText(find.byKey(const Key('json-editor')), '{"plain":1}');
    await tester.waitForDocument();
    await tester.tool('Table');
    expect(find.textContaining('uniform objects'), findsOneWidget);
  });

  testWidgets('INI table edits one key and keeps the adjacent comment', (
    tester,
  ) async {
    await tester.openDocument(
      '; keep\n[server]\nhost=local\n',
      name: 'server.ini',
    );
    await tester.tool('Table');
    expect(find.text('server / host'), findsOneWidget);
    await tester.enterText(_search, 'local');
    await tester.waitForWidget(find.text('1/1'));
    await tester.enterText(_search, '');
    await tester.tapAndSettle(find.text('server / host'));
    await tester.enterText(_dialogField, '"remote"');
    await tester.tapAndSettle(find.text('Apply'));
    await tester.waitForDocument();
    expect(tester.document.editor.text, contains('; keep'));
    expect(tester.document.editor.text, contains('remote'));
    expect(find.text('"remote"'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Graph node callbacks expand, focus, edit and copy the selected path',
    (tester) async {
      await tester.openDocument('{"group":{"id":12},"other":2}');
      await tester.tool('Graph');
      GraphViewport graph() =>
          tester.widget<GraphViewport>(find.byType(GraphViewport));
      const path = r'$["group"]';
      Offset center() => graph().layout.boxes[path]!.center;
      graph().onTap(center());
      await tester.pumpAndSettle();
      expect(graph().layout.nodes, hasLength(4));
      graph().onTap(center());
      await tester.pumpAndSettle();
      expect(graph().layout.nodes, hasLength(3));
      graph().onEdit(center());
      await tester.pumpAndSettle();
      expect(find.text(path), findsOneWidget);
      await tester.tapAndSettle(find.text('Cancel'));
      String? copy;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copy = call.arguments['text'] as String;
          }
          return null;
        },
      );
      for (final item in ['Copy path', 'Edit', 'Focus subtree']) {
        graph().onMenu(center(), const Offset(120, 180));
        await tester.pumpAndSettle();
        await tester.tapAndSettle(find.text(item));
        if (item == 'Edit') {
          expect(find.text(path), findsOneWidget);
          await tester.tapAndSettle(find.text('Cancel'));
        }
      }
      expect(copy, path);
      expect(tester.document.graphRoot, path);
      expect(graph().layout.nodes.map((n) => n.path), [
        path,
        r'$["group"]["id"]',
      ]);
    },
  );
}
