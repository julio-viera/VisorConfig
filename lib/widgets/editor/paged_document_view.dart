import 'package:material_ui/material_ui.dart';

import '../../controllers/editor_document_controller.dart';
import '../../l10n/app_strings.dart';
import '../../models/document_limits.dart';
import '../../themes/editor_text_metrics.dart';
import 'raw_editor.dart';

class PagedDocumentView extends StatefulWidget {
  const PagedDocumentView({
    super.key,
    required this.document,
    required this.language,
    required this.onOpen,
    required this.onEnableEditing,
    required this.showMinimap,
  });
  final EditorDocumentController document;
  final String language;
  final VoidCallback onOpen, onEnableEditing;
  final bool showMinimap;

  @override
  State<PagedDocumentView> createState() => _PagedDocumentViewState();
}

class _PagedDocumentViewState extends State<PagedDocumentView> {
  double? preview;
  String tr(String es, String en) => AppStrings(widget.language).tr(es, en);

  Future<void> navigate({int? page, int direction = 1}) async {
    final d = widget.document;
    final pages = d.paged!;
    if (pages.busy) return;
    if (page == null) {
      if (d.search.text.isEmpty) return;
      await pages.find(d.search.text, direction);
    } else {
      d.search.clear();
      await pages.goTo(page);
    }
    if (!mounted || d.closed) return;
    if (pages.error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('${pages.error}')));
      return;
    }
    if (page == null && pages.selection == null) return;
    final height = EditorTextMetrics(context).lineHeight;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !d.rawScroll.hasClients) return;
      final offset = pages.selection?.start ?? 0;
      final row = pages.selection == null
          ? 0
          : pages.segments.indexWhere((s) => s.end > offset);
      d.rawScroll.jumpTo(
        (row * height).clamp(0.0, d.rawScroll.position.maxScrollExtent),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.document;
    final p = d.paged!;
    final last = p.source.count - 1;
    Widget button(IconData icon, String label, int page) => IconButton(
      icon: Icon(icon),
      tooltip: label,
      onPressed: p.busy || page == p.index || page < 0 || page > last
          ? null
          : () => navigate(page: page),
    );
    return ListenableBuilder(
      listenable: p,
      builder: (context, _) => Column(
        children: [
          Material(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.folder_open),
                  tooltip: tr('Abrir · Ctrl+O', 'Open · Ctrl+O'),
                  onPressed: widget.onOpen,
                ),
                if (p.source.length > editableFileBytes)
                  Text(
                    tr(
                      'Edición disponible hasta 256 MiB',
                      'Editing available up to 256 MiB',
                    ),
                  )
                else
                  TextButton.icon(
                    onPressed: p.busy ? null : widget.onEnableEditing,
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(
                      tr(
                        'Habilitar edición y vistas',
                        'Enable editing and views',
                      ),
                    ),
                  ),
                button(Icons.first_page, tr('Primera página', 'First page'), 0),
                button(
                  Icons.chevron_left,
                  tr('Página anterior', 'Previous page'),
                  p.index - 1,
                ),
                Text(
                  '${preview?.round() ?? p.index + 1} / ${last + 1}',
                  key: const Key('page-number'),
                ),
                button(
                  Icons.chevron_right,
                  tr('Página siguiente', 'Next page'),
                  p.index + 1,
                ),
                button(Icons.last_page, tr('Última página', 'Last page'), last),
                SizedBox(
                  width: 150,
                  child: Slider(
                    min: 1,
                    max: last + 1.0,
                    value: preview ?? p.index + 1.0,
                    onChanged: p.busy
                        ? null
                        : (value) => setState(() => preview = value),
                    onChangeEnd: (value) {
                      setState(() => preview = null);
                      navigate(page: value.round() - 1);
                    },
                  ),
                ),
                SizedBox(
                  width: 190,
                  child: TextField(
                    key: const Key('document-search'),
                    controller: d.search,
                    focusNode: d.searchFocus,
                    maxLength: 4096,
                    decoration: InputDecoration(
                      isDense: true,
                      counterText: '',
                      hintText: tr('Buscar · Enter', 'Search · Enter'),
                      prefixIcon: const Icon(Icons.search, size: 18),
                    ),
                    onChanged: (_) => p.resetSearch(),
                    onEditingComplete: () => navigate(),
                  ),
                ),
                if (p.busy)
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: tr('Cancelar', 'Cancel'),
                    onPressed: p.resetSearch,
                  )
                else ...[
                  Text('${p.current + 1}/${p.total}${p.truncated ? '+' : ''}'),
                  IconButton(
                    icon: const Icon(Icons.keyboard_arrow_up),
                    tooltip: tr('Anterior', 'Previous'),
                    onPressed: p.total == 0
                        ? null
                        : () => navigate(direction: -1),
                  ),
                  IconButton(
                    icon: const Icon(Icons.keyboard_arrow_down),
                    tooltip: tr('Siguiente', 'Next'),
                    onPressed: d.search.text.isEmpty ? null : () => navigate(),
                  ),
                ],
              ],
            ),
          ),
          if (p.busy)
            LinearProgressIndicator(value: p.progress)
          else
            const Divider(height: 1),
          Expanded(
            child: SelectionArea(
              child: RawEditor(
                document: d,
                hint: '',
                showMinimap: widget.showMinimap,
                largeNotice: tr(
                  'Solo lectura · Las líneas se numeran por página',
                  'Read-only · Line numbers restart on each page',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
