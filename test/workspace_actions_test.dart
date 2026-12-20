import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:ui' show AppExitResponse, AppExitType;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visor_config/app/visor_config_app.dart';
import 'package:visor_config/models/launch_request.dart';
import 'package:visor_config/models/json_standard.dart';

import 'package:visor_config/screens/workspace_screen.dart';

import 'widget_helpers.dart';

void main() {
  testWidgets('Window close can be retried after cancellation', (tester) async {
    final exits = <AppExitType>[];
    var flushes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: WorkspaceScreen(
          language: 'en',
          fontSize: 14,
          theme: ThemeMode.system,
          desktopTitleBar: true,
          onSettings: (_, _, _) {},
          beforeExit: () async {
            flushes++;
          },
          exitApplication: (type) async {
            exits.add(type);
            return AppExitResponse.exit;
          },
        ),
      ),
    );
    await tester.waitForDocument();
    await tester.enterText(
      find.byKey(const Key('json-editor')),
      '{"changed":true}',
    );
    await tester.waitForDocument();
    if (Platform.isLinux) {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'window_manager',
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('onEvent', {'eventName': 'close'}),
        ),
        (_) {},
      );
      await tester.pumpAndSettle();
      await tester.tapAndSettle(find.text('Cancel'));
      expect(exits, isEmpty);
    }
    for (var i = 0; i < 2; i++) {
      await tester.tool('Close window');
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        await tester.binding.handleRequestAppExit(),
        AppExitResponse.cancel,
      );
      await tester.tapAndSettle(find.text('Cancel'));
      expect(tester.document.dirty, isTrue);
      expect(exits, isEmpty);
      expect(flushes, 0);
    }
    await tester.tool('Close window');
    await tester.tapAndSettle(find.text('Discard all changes'));
    expect(flushes, 1);
    expect(exits, [AppExitType.required]);
  });

  testWidgets(
    'Discard all changes only appears on app exit and skips remaining tabs',
    (tester) async {
      await tester.pumpWidget(
        const VisorConfigApp(
          launch: LaunchResult(
            documents: [
              LaunchDocument(name: 'first.json', text: '1'),
              LaunchDocument(name: 'second.json', text: '2'),
            ],
          ),
        ),
      );
      await tester.waitForDocument();
      await tester.tapAndSettle(find.byTooltip('Close').last);
      expect(find.text('Discard all changes'), findsNothing);
      await tester.tapAndSettle(find.text('Cancel'));
      final response = tester.binding.handleRequestAppExit();
      await tester.pumpAndSettle();
      expect(find.text('first.json'), findsOneWidget);
      await tester.tapAndSettle(find.text('Discard all changes'));
      expect(find.byType(AlertDialog), findsNothing);
      expect(await response, AppExitResponse.exit);
    },
  );

  testWidgets(
    'JSON formatting, minifying, clipboard paste and format detection',
    (tester) async {
      await tester.openDocument('{"value":null}');
      final d = tester.document;
      await tester.tool('Format');
      await tester.waitForDocument();
      expect(d.editor.text, '{\n  "value": null\n}');
      await tester.tool('Minify');
      await tester.waitForDocument();
      expect(d.editor.text, '{"value":null}');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async =>
            call.method == 'Clipboard.getData' ? {'text': '{"x":1}'} : null,
      );
      await tester.tool('Paste');
      await tester.waitForDocument();
      expect(d.editor.text, '{"x":1}');
      await tester.tool('Document format: JSON');
      await tester.tapAndSettle(
        find.widgetWithText(CheckedPopupMenuItem<String>, 'YAML'),
      );
      await tester.waitForDocument();
      expect(d.formatOverride?.name, 'yaml');
      await tester.tool('Document format: YAML');
      await tester.tapAndSettle(
        find.widgetWithText(CheckedPopupMenuItem<String>, 'Detect format'),
      );
      await tester.waitForDocument();
      expect(d.formatOverride, isNull);
      expect(d.format.name, 'json');
    },
  );

  for (final (name, source) in [
    ('config.ini', '; note\n[main]\nport=80'),
    ('config.env', '# note\nPORT=80'),
    ('config.properties', '! note\nport=80'),
    ('config.yaml', '# note\nport: 80\nenabled: true'),
    ('config.toml', '# note\nport = 80'),
  ]) {
    testWidgets('Format $name requires confirmation and preserves values', (
      tester,
    ) async {
      await tester.openDocument(source, name: name);
      final d = tester.document;
      final before = d.result!.value;
      expect(before, isNotNull);
      await tester.tool('Format');
      await tester.tapAndSettle(find.text('Cancel'));
      expect(d.editor.text, source);
      await tester.tool('Format');
      await tester.tapAndSettle(find.widgetWithText(FilledButton, 'Format'));
      await tester.waitForDocument();
      expect(d.editor.text, isNot(contains('note')));
      expect(d.result!.value, before);
    });
  }

  testWidgets(
    'Schema validation and switching the JSON standard revalidate the editor',
    (tester) async {
      await tester.openDocument('{"x":1}');
      await tester.tool('Schema');
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        '{"type":"object","required":["missing"]}',
      );
      await tester.tapAndSettle(find.text('Validate'));
      await tester.waitForDocument();
      expect(tester.document.result!.issues, isNotEmpty);
      await tester.tool('Document format: JSON');
      await tester.ensureVisible(find.text(jsonSchemaWithComments));
      await tester.tapAndSettle(
        find.widgetWithText(
          CheckedPopupMenuItem<String>,
          jsonSchemaWithComments,
        ),
      );
      await tester.waitForDocument();
      expect(tester.document.editor.jsonComments, isTrue);
      await tester.enterText(
        find.byKey(const Key('json-editor')),
        '// comment\n{"missing":true}',
      );
      await tester.waitForDocument();
      expect(tester.document.result!.valid, isTrue);
    },
  );

  testWidgets('Exit prompts for every edited tab and honors cancellation', (
    tester,
  ) async {
    await tester.pumpWidget(
      const VisorConfigApp(
        launch: LaunchResult(
          documents: [
            LaunchDocument(name: 'first.json', text: '1'),
            LaunchDocument(name: 'second.json', text: '2'),
          ],
        ),
      ),
    );
    await tester.waitForDocument();
    for (final cancel in [true, false]) {
      final response = tester.binding.handleRequestAppExit();
      await tester.pumpAndSettle();
      expect(find.text('first.json'), findsOneWidget);
      await tester.tapAndSettle(find.text('Discard'));
      expect(find.text('second.json'), findsOneWidget);
      await tester.tapAndSettle(find.text(cancel ? 'Cancel' : 'Discard'));
      expect(
        await response,
        cancel ? AppExitResponse.cancel : AppExitResponse.exit,
      );
      expect(tester.document.editor.text, '2');
    }
  });

  testWidgets(
    'Compare requires two parsed documents and shows their differences',
    (tester) async {
      await tester.openDocument('{"version":1}');
      await tester.tool('Compare JSON');
      expect(find.textContaining('Open two valid'), findsOneWidget);
      await tester.tool('New · Ctrl+N');
      await tester.waitForDocument();
      await tester.tap(find.byTooltip('Compare JSON'));
      await tester.waitForWidget(find.byKey(const Key('diff-next')));
      expect(find.text('Compare documents'), findsOneWidget);
      expect(find.textContaining('example.json'), findsWidgets);
    },
  );

  testWidgets('Oversized SVG export can be canceled before the file dialog', (
    tester,
  ) async {
    await tester.openDocument(jsonEncode(List.filled(2001, 0)));
    await tester.tool('Export');
    await tester.tapAndSettle(find.text('SVG'));
    expect(find.text('Partial export'), findsOneWidget);
    expect(find.text('2000 / 2002'), findsOneWidget);
    await tester.tapAndSettle(find.text('Cancel'));
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.document.result!.nodes, hasLength(2002));
  });

  testWidgets('Compact drawer creates, selects and closes documents', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(520, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const VisorConfigApp());
    await tester.waitForDocument();
    await tester.tool('Tabs');
    await tester.tapAndSettle(find.text('New document'));
    expect(tester.document.name, 'Untitled 2');
    await tester.tool('Tabs');
    await tester.tapAndSettle(find.text('Untitled 1'));
    expect(tester.document.name, 'Untitled 1');
    await tester.tool('Tabs');
    await tester.tapAndSettle(find.byTooltip('Close').last);
    expect(find.text('Untitled 2'), findsNothing);
    await tester.tapAndSettle(find.text('Settings'));
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tapAndSettle(find.text('Close'));
    await tester.tool('New');
    expect(tester.document.name, 'Untitled 3');
  });

  testWidgets('Dropping multiple files leaves an unsaved draft intact', (
    tester,
  ) async {
    await tester.openDocument('{"draft":true}');
    final target = tester.widget<DropTarget>(find.byType(DropTarget));
    final event = DropEventDetails(
      localPosition: Offset.zero,
      globalPosition: Offset.zero,
    );
    target.onDragEntered!(event);
    await tester.pump();
    target.onDragExited!(event);
    await tester.pump();
    target.onDragDone!(
      DropDoneDetails(
        localPosition: Offset.zero,
        globalPosition: Offset.zero,
        files: [
          for (final n in [1, 2])
            DropItemFile.fromData(
              utf8.encode('$n'),
              name: 'drop$n.json',
              path: '/tmp/drop$n.json',
            ),
        ],
      ),
    );
    await tester.waitForWidget(find.text('drop2.json'));
    await tester.waitForDocument();
    expect(tester.document.editor.text, '2');
    await tester.tapAndSettle(find.text('drop1.json'));
    expect(tester.document.editor.text, '1');
    await tester.ensureVisible(find.text('● example.json'));
    await tester.pumpAndSettle();
    await tester.tapAndSettle(find.text('● example.json'));
    expect(tester.document.editor.text, '{"draft":true}');
  });
}
