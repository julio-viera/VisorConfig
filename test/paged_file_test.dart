import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visor_config/app/visor_config_app.dart';
import 'package:visor_config/controllers/paged_document_controller.dart';
import 'package:visor_config/models/launch_request.dart';
import 'package:visor_config/repositories/document_repository.dart';
import 'package:visor_config/services/paged_file.dart';
import 'package:visor_config/widgets/editor/paged_document_view.dart';

import 'package:visor_config/services/document_export_service.dart';
import 'package:visor_config/services/json_parser.dart';

import 'package:re_editor/re_editor.dart';

import 'widget_helpers.dart';

class _VirtualFile extends XFile {
  _VirtualFile(this.size) : super('virtual.json');
  final int size;
  final reads = <(int, int)>[];
  @override
  Future<int> length() async => size;
  @override
  Stream<Uint8List> openRead([int? start, int? end]) async* {
    reads.add((start!, end!));
    if (end - start > PagedFile.pageSize + 3) {
      throw StateError('Unbounded read');
    }
    yield utf8.encode('x' * (end - start));
  }
}

void main() {
  const size = PagedFile.pageSize;
  test(
    'Full load rejects changes, cancellation and huge allocations',
    () async {
      final file = XFile.fromData(utf8.encode('hello'));
      final repository = DocumentRepository();
      for (final size in [4, 6, 1 << 31]) {
        final p = PagedDocumentController(PagedFile(file, size), 'old');
        addTearDown(p.dispose);
        expect(await p.loadFull(repository), isNull);
        expect(p.error, isA<FileSystemException>());
        expect(p.text, 'old');
      }
      final p = PagedDocumentController(PagedFile(file, 5), 'old');
      addTearDown(p.dispose);
      final loading = p.loadFull(repository);
      p.resetSearch();
      expect(await loading, isNull);
      expect(p.error, isNull);
      expect(p.text, 'old');
      expect(await p.loadFull(repository), 'hello');
    },
  );

  test('Structured views can address over 500000 nodes above 32 MiB', () {
    final entry = '"${'v' * 66}"';
    final source = '[${List.filled(500001, entry).join(',')}]';
    expect(source.length, greaterThan(DocumentRepository.maxFileBytes));
    final parsed = parseDocument({'text': source});
    expect(parsed.error, isNull);
    expect(parsed.nodes, hasLength(500002));
    expect(parsed.nodes.last.path, r'$[500000]');
  });

  test('Large JSON scalar survives parsing and full export', () async {
    final data = 'a' * (33 * 1024 * 1024);
    final source = '["$data"]';
    final parsed = parseDocument({'text': source});
    expect(parsed.error, isNull);
    expect(parsed.nodes.last.preview.length, lessThan(300));
    final bytes = await DocumentExportService().encode(
      parsed.value,
      [],
      'json',
      sourceLength: source.length,
    );
    expect(jsonDecode(utf8.decode(bytes)).single == data, isTrue);
  });

  test(
    'Opening and seeking in an 8 GiB file reads only the requested ranges',
    () async {
      final file = _VirtualFile(8 * 1024 * 1024 * 1024 + 9);
      final opened = await DocumentRepository().open(file);
      final source = opened.pages!;
      expect(opened.text.length, size);
      expect(file.reads, [(0, size + 3)]);
      expect(await source.read(source.count - 1), 'x' * 9);
      expect(file.reads.last, (file.size - 9, file.size));
      expect(file.reads, hasLength(2));
    },
  );

  for (final suffix in ['🙂xyz', 'é', '猫', 'abc', '\ufeffabc']) {
    test(
      'Random reads preserve Unicode at the page edge for $suffix',
      () async {
        final text =
            'a' * (size - (suffix.startsWith('\ufeff') ? 0 : 1)) + suffix;
        final bytes = utf8.encode(text);
        final source = PagedFile(XFile.fromData(bytes), bytes.length);
        final last = await source.read(1);
        final first = await source.read(0);
        expect(first + last, text);
      },
    );
  }

  test(
    'Search follows matches spanning page boundaries, wraps, and resets',
    () async {
      final text = 'x' * (size - 2) + 'teST\nnew test';
      final bytes = utf8.encode(text);
      final source = PagedFile(XFile.fromData(bytes), bytes.length);
      final pages = PagedDocumentController(source, await source.read(0));
      addTearDown(pages.dispose);
      await pages.find('test', 1);
      expect(pages.total, 2);
      expect(pages.index, 0);
      expect(pages.text.substring(pages.selection!.start), 'teST');
      await pages.find('test', 1);
      expect(pages.index, 1);
      expect(pages.text.substring(pages.selection!.start), 'test');
      await pages.find('test', 1);
      expect(pages.current, 0);
      await pages.find('test', -1);
      expect(pages.current, 1);
      await pages.goTo(0);
      expect(pages.total, 0);
      expect(pages.selection, isNull);
      await pages.find('absent', 1);
      expect(pages.total, 0);
      expect(pages.busy, isFalse);
    },
  );

  test(
    'Search cancellation stops scanning and frequent matches are capped',
    () async {
      final bytes = utf8.encode('a' * (size * 4));
      final source = PagedFile(XFile.fromData(bytes), bytes.length);
      final pages = PagedDocumentController(source, await source.read(0));
      addTearDown(pages.dispose);
      var visited = 0;
      void cancel() {
        if (pages.progress != null) {
          visited++;
          pages.resetSearch();
        }
      }

      pages.addListener(cancel);
      await pages.find('missing', 1);
      pages.removeListener(cancel);
      expect(visited, 1);
      expect(pages.busy, isFalse);
      await pages.find('a', 1);
      expect(pages.total, 10000);
      expect(pages.truncated, isTrue);
    },
  );

  test('Failed page read leaves the last readable page visible', () async {
    final bytes = utf8.encode('a' * size);
    final source = PagedFile(XFile.fromData(bytes), size * 2);
    final pages = PagedDocumentController(source, 'original');
    addTearDown(pages.dispose);
    await pages.goTo(1);
    expect(pages.error, isNotNull);
    expect(pages.index, 0);
    expect(pages.text, 'original');
    expect(pages.busy, isFalse);
  });

  testWidgets(
    '33 MiB JSON supports paging, full editing, views and safe saving',
    (tester) async {
      final folder = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('visor-pages-'),
      ))!;
      addTearDown(() => folder.delete(recursive: true));
      final file = File('${folder.path}/large.json');
      await tester.runAsync(() async {
        final output = file.openWrite();
        output.write('[{"id":"first"},\n');
        final chunk = '${' ' * 1023}\n';
        final block = chunk * 1024;
        for (var i = 0; i < 33; i++) {
          output.write(block);
        }
        output.write('{"id":"last"}]');
        await output.close();
      });
      await tester.pumpWidget(
        VisorConfigApp(
          launch: LaunchResult(
            documents: [
              LaunchDocument(text: '', path: file.path, deferred: true),
            ],
          ),
        ),
      );
      final viewer = find.byType(PagedDocumentView);
      await tester.waitForWidget(viewer);
      final d = tester.widget<PagedDocumentView>(viewer).document;
      final p = d.paged!;
      expect(p.source.length, greaterThan(DocumentRepository.maxFileBytes));
      expect(find.text('[{"id":"first"},'), findsOneWidget);
      expect(d.dirty, isFalse);
      expect(d.result, isNull);
      expect(d.parsing, isFalse);
      expect(find.byTooltip('Save · Ctrl+S'), findsNothing);
      await tester.tap(find.byTooltip('Next page'));
      await tester.pumpUntil(() => p.index == 1, 'next page');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Previous page'));
      await tester.pumpUntil(() => p.index == 0, 'previous page');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Last page'));
      await tester.pumpUntil(() => p.index == p.source.count - 1, 'final page');
      await tester.pumpAndSettle();
      expect(find.text('{"id":"last"}]'), findsOneWidget);
      await tester.tap(find.byTooltip('First page'));
      await tester.pumpUntil(() => p.index == 0, 'first page');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(d.searchFocus.hasFocus, isTrue);
      await tester.enterText(find.byKey(const Key('document-search')), 'LAST');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpUntil(
        () => p.total == 1 && !p.busy,
        'full file search',
        interval: const Duration(milliseconds: 1),
      );
      await tester.pumpAndSettle();
      expect(p.index, p.source.count - 1);
      expect(d.searchFocus.hasFocus, isTrue);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(await tester.runAsync(file.length), p.source.length);
      await tester.tap(find.text('Enable editing and views'));
      await tester.pumpUntil(
        () => !d.paginated && !d.parsing,
        'full load',
        interval: const Duration(milliseconds: 1),
      );
      await tester.pumpAndSettle();
      expect(d.result!.error, isNull);
      expect(d.result!.value.last['id'], 'last');
      expect(d.dirty, isFalse);
      expect(d.path, file.path);
      for (final mode in [
        'Tree',
        'Table',
        'Graph',
        'Diagram',
        'Radial graph',
        'Raw',
      ]) {
        await tester.tool(mode);
        expect(d.mode, mode.split(' ').first.toLowerCase());
      }
      final code = tester
          .widget<CodeEditor>(find.byType(CodeEditor))
          .controller!;
      code.replaceSelection(
        'edited',
        const CodeLineSelection(
          baseIndex: 0,
          baseOffset: 8,
          extentIndex: 0,
          extentOffset: 13,
        ),
      );
      await tester.pump();
      expect(d.editor.pieces!.hasSnapshot, isFalse);
      expect(d.dirty, isTrue);
      await tester.tap(find.byTooltip('Save · Ctrl+S'));
      await tester.pumpUntil(() => !d.dirty, 'save large document');
      await tester.waitForDocument();
      expect(d.result!.value.first['id'], 'edited');
      expect(await tester.runAsync(file.length), p.source.length + 1);
      expect(
        await tester.runAsync(
          () async => (await file.readAsString()) == d.editor.text,
        ),
        isTrue,
      );
      await tester.tool('Minify');
      await tester.pumpUntil(() => d.editor.text.length < 100, 'minify');
      await tester.waitForDocument();
      expect(d.editor.text, '[{"id":"edited"},{"id":"last"}]');
      await tester.pumpWidget(const SizedBox());
    },
  );
}
