import 'package:flutter_test/flutter_test.dart';
import 'package:visor_config/app/visor_config_app.dart';
import 'package:visor_config/controllers/editor_document_controller.dart';
import 'package:visor_config/models/app_settings.dart';
import 'package:visor_config/models/launch_request.dart';
import 'package:visor_config/widgets/editor/document_toolbar.dart';

extension WorkspaceTester on WidgetTester {
  EditorDocumentController get document =>
      widget<DocumentToolbar>(find.byType(DocumentToolbar)).document;

  Future<void> openDocument(
    String source, {
    String name = 'example.json',
    bool minimap = false,
  }) async {
    await pumpWidget(
      VisorConfigApp(
        initialSettings: AppSettings(showMinimap: minimap),
        launch: LaunchResult(
          documents: [LaunchDocument(name: name, text: source)],
        ),
      ),
    );
    await waitForDocument();
    expect(document.result!.error, isNull);
  }

  Future<void> tapAndSettle(Finder target) async {
    await tap(target);
    await pumpAndSettle();
  }

  Future<void> tool(String label) => tapAndSettle(find.byTooltip(label));

  // Pump virtual time for debouncing and yield to real isolate and I/O events.
  Future<void> pumpUntil(
    bool Function() ready,
    String description, {
    Duration interval = const Duration(milliseconds: 10),
  }) async {
    final elapsed = Stopwatch()..start();
    while (true) {
      await pump(const Duration(milliseconds: 50));
      if (ready()) return;
      if (elapsed.elapsed > const Duration(seconds: 8)) {
        fail('Timed out waiting for $description');
      }
      await runAsync(() => Future<void>.delayed(interval));
    }
  }

  Future<void> waitForDocument() async {
    await pumpUntil(
      () =>
          find.byType(DocumentToolbar).evaluate().isNotEmpty &&
          !document.parsing &&
          document.result != null,
      'document validation',
    );
    await pumpAndSettle();
  }

  Future<void> waitForWidget(Finder finder) =>
      pumpUntil(() => finder.evaluate().isNotEmpty, finder.toString());
}
