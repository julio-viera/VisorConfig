import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visor_config/controllers/document_file_controller.dart';
import 'package:visor_config/controllers/editor_document_controller.dart';
import 'package:visor_config/controllers/workspace_controller.dart';
import 'package:visor_config/repositories/document_repository.dart';
import 'package:visor_config/services/file_dialog_service.dart';

class _DisconnectedFile extends XFile {
  _DisconnectedFile(super.path);

  @override
  Future<int> length() async => 32;

  @override
  Stream<Uint8List> openRead([int? start, int? end]) async* {
    yield utf8.encode('{"partial":');
    throw FileSystemException('Connection lost', path);
  }
}

class _Dialogs extends FileDialogService {
  String? destination;
  final suggestions = <String>[];
  bool allow = true;

  @override
  Future<FileSaveLocation?> saveLocation({
    required String suggestedName,
  }) async {
    suggestions.add(suggestedName);
    return destination == null ? null : FileSaveLocation(destination!);
  }

  @override
  Future<String?> authorizeSavePath(String path) async => allow ? path : null;
}

class _Files extends DocumentRepository {
  final writes = <(String, List<int>)>[];
  var writeStarted = Completer<void>();
  Completer<void>? gate;
  bool denied = false;

  @override
  Stream<FileSystemEvent> watch(String path) => const Stream.empty();

  @override
  Future<void> write(String path, List<int> bytes) async {
    writes.add((path, bytes));
    if (!writeStarted.isCompleted) writeStarted.complete();
    await gate?.future;
    if (denied) throw FileSystemException('Permission denied', path);
  }
}

void main() {
  late WorkspaceController workspace;
  late DocumentFileController controller;
  late EditorDocumentController doc;
  late _Dialogs dialogs;
  late _Files files;
  late List<Object> errors;
  late Directory folder;
  String path(String name) => '${folder.path}/$name';
  Future<void> export(String kind) => controller.export(
    kind,
    confirmTruncation: (_) => fail('Unexpected truncation'),
  );

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('visor-workflow-');
    workspace = WorkspaceController();
    dialogs = _Dialogs();
    files = _Files();
    errors = [];
    doc = workspace.add(
      untitledLabel: 'Draft',
      name: 'data.json',
      text: '[{"key":1},{"key":2}]',
    );
    controller = DocumentFileController(
      workspace: workspace,
      files: files,
      dialogs: dialogs,
      ensureDocument: () => workspace.add(untitledLabel: 'Empty'),
      confirmReload: (_) async => false,
      message: errors.add,
      changed: () {},
      revealActiveTab: () {},
    );
  });
  tearDown(() async {
    controller.dispose();
    workspace.dispose();
    await folder.delete(recursive: true);
  });

  test(
    'Queued saves serialize snapshots and retain later unsaved edits',
    () async {
      dialogs.destination = path('saved.json');
      files.gate = Completer<void>();
      doc.editor.text = '1';
      final first = controller.save(doc);
      await files.writeStarted.future;
      doc.editor.text = '2';
      final second = controller.save(doc);
      expect(files.writes, hasLength(1));
      expect(controller.pendingSave(doc), isNotNull);
      files.gate!.complete();
      expect(await first, isTrue);
      expect(await second, isTrue);
      expect(files.writes.map((w) => utf8.decode(w.$2)), ['1', '2']);
      expect(dialogs.suggestions, ['data.json']);
      expect(doc.name, 'saved.json');
      expect(doc.savedText, '2');
      expect(controller.pendingSave(doc), isNull);
      files.gate = Completer<void>();
      files.writeStarted = Completer<void>();
      doc.editor.text = '3';
      final third = controller.save(doc);
      await files.writeStarted.future;
      doc.editor.text = '4';
      files.gate!.complete();
      expect(await third, isTrue);
      expect(doc.savedText, '3');
      expect(doc.dirty, isTrue);
    },
  );

  test(
    'Save As cancellation, denied access and retry preserve original identity',
    () async {
      final original = doc.savedText;
      doc.editor.text = '{"edit":1}';
      expect(await controller.save(doc, saveAs: true), isFalse);
      dialogs.destination = path('renamed.yaml');
      dialogs.allow = false;
      expect(await controller.save(doc, saveAs: true), isFalse);
      expect(files.writes, isEmpty);
      dialogs.allow = true;
      files.denied = true;
      expect(await controller.save(doc, saveAs: true), isFalse);
      expect(errors.single.toString(), contains('Permission denied'));
      expect(doc.path, isNull);
      expect(doc.savedText, original);
      expect(doc.dirty, isTrue);
      files.denied = false;
      expect(await controller.save(doc, saveAs: true), isTrue);
      expect(doc.path, dialogs.destination);
      expect(doc.editor.format.name, 'yaml');
      expect(doc.dirty, isFalse);
    },
  );

  test('A drop continues after a missing file and resolves aliases without losing edits', () async {
    final first = await File(path('one.json')).writeAsString('1');
    final second = await File(path('two.json')).writeAsString('2');
    final alias = await Link(path('alias.json')).create(first.path);
    await controller.open([
      XFile(first.path),
      XFile(path('missing.json')),
      XFile(second.path),
    ]);
    expect(errors.single, isA<FileSystemException>());
    expect(workspace.documents.map((d) => d.name), [
      'data.json',
      'one.json',
      'two.json',
    ]);
    final one = workspace.documents[1]..editor.text = '42';
    await controller.openFile(XFile(alias.path));
    expect(workspace.current, same(one));
    expect(one.editor.text, '42');
    expect(workspace.documents, hasLength(3));
    expect(await controller.focusOpenFileAsync(second.path), isTrue);
    expect(workspace.current.editor.text, '2');
    expect(await controller.focusOpenFileAsync(path('missing.json')), isFalse);
  });

  test('A network disconnect discards partial data and allows reopening the same path', () async {
    final remote = path('network.json');
    doc.editor.text = '{"local":1}';
    await controller.open([_DisconnectedFile(remote)]);
    expect(errors.single.toString(), contains('Connection lost'));
    expect(workspace.documents.single, same(doc));
    expect(doc.editor.text, '{"local":1}');
    expect(doc.dirty, isTrue);
    await File(remote).writeAsString('{"complete":true}');
    await controller.open([XFile(remote)]);
    expect(workspace.documents, hasLength(2));
    expect(workspace.current.editor.text, '{"complete":true}');
    expect(workspace.current.dirty, isFalse);
  });

  test('Deferred opens reject folders and missing files, recover with a regular file', () async {
    for (final input in [folder.path, path('absent')]) {
      await expectLater(
        controller.openFile(XFile(input), checkType: true),
        throwsA(isA<FileSystemException>()),
      );
      expect(workspace.current, same(doc));
      expect(workspace.documents, hasLength(1));
    }
    final file = await File(path('actual.json')).writeAsString('{"ok":true}');
    await controller.openFile(XFile(file.path), checkType: true);
    expect(workspace.current.editor.text, '{"ok":true}');
    expect(workspace.current.loading, isFalse);
  });

  test(
    'Export writes requested bytes without changing the source document',
    () async {
      await doc.validate();
      for (final kind in ['json', 'csv', 'svg', 'png']) {
        dialogs.destination = path('out.$kind');
        await export(kind);
        expect(errors, isEmpty);
        final (target, bytes) = files.writes.last;
        expect(target, dialogs.destination);
        expect(dialogs.suggestions.last, 'data.$kind');
        switch (kind) {
          case 'json':
            expect(jsonDecode(utf8.decode(bytes)), jsonDecode(doc.editor.text));
          case 'csv':
            expect(utf8.decode(bytes).trim().split(RegExp(r'\r?\n')), [
              '"key"',
              '"1"',
              '"2"',
            ]);
          case 'svg':
            expect(utf8.decode(bytes), contains('<svg'));
          case 'png':
            expect(bytes.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
        }
      }
      expect(doc.dirty, isFalse);
      expect(doc.path, isNull);
      expect(doc.name, 'data.json');
    },
  );

  test(
    'Export cancellation, refused path, write error and duplicate keys',
    () async {
      doc.editor.text = '{"KEY":"ok"}';
      await doc.validate();
      await export('dotenv');
      expect(dialogs.suggestions.single, 'data.env');
      dialogs.destination = path('out.json');
      dialogs.allow = false;
      await export('json');
      expect(files.writes, isEmpty);
      dialogs.allow = true;
      files.denied = true;
      await export('json');
      expect(errors.single.toString(), contains('Permission denied'));
      doc.editor.text = '{"a":1,"a":2}';
      await doc.validate();
      await export('json');
      expect(errors.last, doc.result!.issues.first);
      expect(files.writes, hasLength(1));
      expect(doc.dirty, isTrue);
    },
  );

  test(
    'Large graph export requires explicit permission before choosing a path',
    () async {
      doc.editor.text = jsonEncode(List.generate(2001, (i) => i));
      await doc.validate();
      final totals = <int>[];
      await controller.export(
        'svg',
        confirmTruncation: (n) async {
          totals.add(n);
          return false;
        },
      );
      expect(totals, [2002]);
      expect(dialogs.suggestions, isEmpty);
      expect(files.writes, isEmpty);
    },
  );

  test('Repository replaces a symlink target atomically and cleans up staging files', () async {
    final repo = DocumentRepository();
    final target = path('original.json');
    await repo.write(target, utf8.encode('1'));
    final alias = await Link(path('link.json')).create(target);
    await repo.write(alias.path, utf8.encode('2'));
    expect(await alias.exists(), isTrue);
    expect(await repo.readPath(target), '2');
    expect(await folder.list().length, 2);
  });
}
