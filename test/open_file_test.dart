import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visor_config/app/visor_config_app.dart';
import 'package:visor_config/repositories/settings_repository.dart';
import 'package:visor_config/services/file_dialog_service.dart';

class SlowFile extends XFile {
  SlowFile() : super('/tmp/slow.json');
  final ready = Completer<int>();
  @override
  Future<int> length() => ready.future;
  @override
  Stream<Uint8List> openRead([int? start, int? end]) async* {
    yield utf8.encode('{"loaded":true}');
  }
}

class FakeSelector extends FileSelectorPlatform {
  int opens = 0, saves = 0;
  final initialDirectories = <String?>[];
  XFile? selected;
  String? savePath;
  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    opens++;
    initialDirectories.add(initialDirectory);
    return selected;
  }

  @override
  Future<FileSaveLocation?> getSaveLocation({
    List<XTypeGroup>? acceptedTypeGroups,
    SaveDialogOptions options = const SaveDialogOptions(),
  }) async {
    saves++;
    return savePath == null ? null : FileSaveLocation(savePath!);
  }
}

void main() {
  late FakeSelector selector;
  setUp(() {
    final previous = FileSelectorPlatform.instance;
    selector = FakeSelector();
    FileSelectorPlatform.instance = selector;
    addTearDown(() => FileSelectorPlatform.instance = previous);
    selector.selected = XFile.fromData(
      utf8.encode('{"opened":true}'),
      path: '/tmp/visor-open-test.json',
      name: 'visor-open-test.json',
    );
  });
  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 350));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pumpAndSettle();
  }

  String contents(WidgetTester tester) => tester
      .widget<TextField>(find.byKey(const Key('json-editor')))
      .controller!
      .text;
  testWidgets('Open replaces focused tab and leaves other tabs unchanged', (
    tester,
  ) async {
    await tester.pumpWidget(const VisorConfigApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New · Ctrl+N'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open · Ctrl+O'));
    await settle(tester);
    expect(contents(tester), '{"opened":true}');
    expect(find.text('Untitled 2'), findsNothing);
    expect(find.text('visor-open-test.json'), findsOneWidget);
    expect(
      tester
          .widget<ListView>(find.byKey(const Key('document-tabs')))
          .childrenDelegate
          .estimatedChildCount,
      2,
    );
    await tester.tap(find.text('Untitled 1'));
    await tester.pumpAndSettle();
    expect(contents(tester), '{\n  \n}');
  });
  testWidgets('Open keeps edited tabs and close still checks unsaved changes', (
    tester,
  ) async {
    await tester.pumpWidget(const VisorConfigApp());
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('json-editor')),
      '{"unsaved":1}',
    );
    await tester.tap(find.byTooltip('Open · Ctrl+O'));
    await settle(tester);
    expect(contents(tester), '{"opened":true}');
    await tester.tap(find.text('● Untitled 1'));
    await tester.pumpAndSettle();
    expect(contents(tester), '{"unsaved":1}');
    await tester.tap(find.byTooltip('Close').first);
    await tester.pumpAndSettle();
    expect(find.text('Unsaved changes'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(selector.saves, 1);
    expect(contents(tester), '{"unsaved":1}');
    selector.selected = null;
    await tester.tap(find.byTooltip('Open · Ctrl+O'));
    await settle(tester);
    expect(contents(tester), '{"unsaved":1}');
  });

  testWidgets('Finishing a background read leaves the selected tab active', (
    tester,
  ) async {
    final file = SlowFile();
    selector.selected = file;
    await tester.pumpWidget(const VisorConfigApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open · Ctrl+O'));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('Untitled 1'));
    await tester.pump();
    file.ready.complete(15);
    await settle(tester);
    expect(contents(tester), '{\n  \n}');
    await tester.tap(find.text('slow.json'));
    await tester.pumpAndSettle();
    expect(contents(tester), '{"loaded":true}');
  });

  for (final closeEarly in [false, true]) {
    testWidgets(
      'Slow open shows progress and handles ${closeEarly ? "close" : "failure"}',
      (tester) async {
        final file = SlowFile();
        selector.selected = file;
        await tester.pumpWidget(const VisorConfigApp());
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Open · Ctrl+O'));
        await tester.pump();
        await tester.pump();
        expect(find.text('slow.json'), findsOneWidget);
        expect(find.byKey(const Key('file-loading')), findsOneWidget);
        expect(find.byKey(const Key('json-editor')), findsNothing);
        if (closeEarly) {
          await tester.tap(find.byTooltip('Close').last);
          await tester.pumpAndSettle();
        }
        file.ready.completeError(const FileSystemException('read failed'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('file-loading')), findsNothing);
        expect(
          find.textContaining('read failed'),
          closeEarly ? findsNothing : findsOneWidget,
        );
        expect(contents(tester), '{\n  \n}');
      },
    );
  }
  testWidgets('Open remembers its folder across restart; cancel keeps it', (
    tester,
  ) async {
    final directory = await tester.runAsync(
      () => Directory.systemTemp.createTemp('visor-folder-'),
    );
    final folder = Directory('${directory!.path}/JSON documents');
    await tester.runAsync(() => folder.create());
    final repository = SettingsRepository(directory: directory);
    selector.selected = XFile.fromData(
      utf8.encode('{}'),
      path: '${folder.path}/example.json',
      name: 'example.json',
    );
    await tester.pumpWidget(VisorConfigApp(settingsStore: repository));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open · Ctrl+O'));
    await settle(tester);
    expect(selector.initialDirectories, [null]);
    var restored = await tester.runAsync(() => repository.load());
    for (var i = 0; i < 10 && restored!.lastOpenDirectory == null; i++) {
      await settle(tester);
      restored = await tester.runAsync(() => repository.load());
    }
    expect(restored!.lastOpenDirectory, folder.path);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    selector.selected = null;
    await tester.pumpWidget(
      VisorConfigApp(initialSettings: restored, settingsStore: repository),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open · Ctrl+O'));
    await settle(tester);
    expect(selector.initialDirectories.last, folder.path);
    expect(
      (await tester.runAsync(() => repository.load()))!.lastOpenDirectory,
      folder.path,
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.runAsync(() => directory.delete(recursive: true));
  });

  test(
    'Missing remembered folder falls back to the default selector location',
    () async {
      selector.selected = null;
      await FileDialogService().open(
        initialDirectory: '/missing-visor-directory/nonexistent',
      );
      expect(selector.initialDirectories, [null]);
    },
  );
}
