/// A keep-alive designer↔preview workspace.
///
/// Composes [JetReportDesigner] and [JetReportPreview] in an [IndexedStack] so
/// both stay mounted: switching modes is a pure visibility toggle (instant in
/// both directions, no canvas re-record). Entering preview renders the report
/// behind a loading indicator, caching it by template identity so an unedited
/// round trip is free.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../data/data_schema.dart';
import '../domain/report_definition.dart';
import '../expression/host_functions.dart';
import '../rendering/engine/rendered_report.dart';
import '../rendering/text/jet_font.dart';
import 'controller/jet_report_designer_controller.dart';
import 'host_callback.dart';
import 'jet_report_designer.dart';
import 'layout/unified_top_bar.dart';
import 'layout/workspace_mode_switch.dart';
import 'preview/jet_report_preview.dart';

/// Renders [definition] into a [RenderedReport] for the preview. The host owns
/// the data source and render options; returning a `Future` lets a host render
/// off-thread without an API change (the workspace shows its loading indicator
/// until it completes).
typedef ReportRenderCallback = FutureOr<RenderedReport> Function(
    ReportDefinition definition);

/// One workspace that hosts both the report designer and its preview, keeping
/// both alive so switching between them is instant.
///
/// ```dart
/// JetReportWorkspace(
///   controller: controller,
///   dataSchema: schema,
///   renderReport: (ReportDefinition d) =>
///       JetReportEngine().renderDefinition(d, dataSource, options: options),
///   onSaveRequested: (ReportDefinition d) => write(JetReportFormat.encodeDefinitionJson(d)),
///   onExportPdf: (RenderedReport r) async =>
///       save(await const JetReportExporter().toPdf(r)),
/// );
/// ```
class JetReportWorkspace extends StatefulWidget {
  /// Creates the workspace over [controller], rendering the preview with
  /// [renderReport].
  const JetReportWorkspace({
    super.key,
    required this.controller,
    required this.renderReport,
    this.dataSchema,
    this.onSaveRequested,
    this.onOpenRequested,
    this.onSelectDataSchema,
    this.onError,
    this.onExportPdf,
    this.onPrint,
    this.loadingBuilder,
    this.fonts = const <JetFontFamily>[],
    this.showBuiltInFonts = true,
    this.functions = const <JetFunction>[],
  });

  /// The model + undo history shared with the designer canvas and panels.
  final JetReportDesignerController controller;

  /// Produces the [RenderedReport] shown in preview from the live definition.
  ///
  /// The rendered report is cached until the definition changes. Passing a
  /// different callback (or a different [dataSchema]) also invalidates it, so a
  /// host that switches its data rebuilds with a new callback and the next
  /// preview shows the new data.
  final ReportRenderCallback renderReport;

  /// The data-source structure shown in the designer's Data Source panel.
  /// Changing it invalidates the cached preview (see [renderReport]).
  final JetDataSchema? dataSchema;

  /// Forwarded to the designer's Save action (the host persists the template).
  final ReportSaveRequestedCallback? onSaveRequested;

  /// Forwarded to the designer's Open action.
  final ReportOpenRequestedCallback? onOpenRequested;

  /// Forwarded to [JetReportDesigner.onSelectDataSchema]: invoked when the
  /// author taps "Select data source" in an empty Data Source panel.
  final ReportSelectDataSourceCallback? onSelectDataSchema;

  /// Forwarded to the embedded [JetReportDesigner.onError] and
  /// [JetReportPreview.onError]: invoked when a host Save/Open/Preview, export
  /// or print callback throws or rejects. Null ⇒ errors propagate.
  final ReportErrorCallback? onError;

  /// Invoked with the **current** rendered report when the preview's export
  /// action fires; null ⇒ no export action. The host performs the I/O. May be
  /// async: see [JetReportPreview.onExportPdf]. A failure goes to [onError].
  final RenderedReportCallback? onExportPdf;

  /// Invoked with the **current** rendered report when the preview's print
  /// action fires; null ⇒ no print action. Behaves as [onExportPdf].
  final RenderedReportCallback? onPrint;

  /// Builds the indicator shown while a render is in flight; null ⇒ a themed
  /// indeterminate progress bar.
  final WidgetBuilder? loadingBuilder;

  /// Host-contributed font families, forwarded to the nested
  /// [JetReportDesigner.fonts] (022). The preview/export side picks up the same
  /// fonts via the host's [renderReport] callback (`RenderOptions.fonts`) — so
  /// pass the **same** `List<JetFontFamily>` to both for design == preview ==
  /// export.
  final List<JetFontFamily> fonts;

  /// Forwarded to [JetReportDesigner.showBuiltInFonts] (022): whether the
  /// built-in Default family appears in the family picker. Defaults to
  /// `true`; set `false` to offer only your [fonts] catalog (Default stays the
  /// silent render fallback).
  final bool showBuiltInFonts;

  /// The host's own expression functions, forwarded to the nested
  /// [JetReportDesigner.functions]. The preview computes them through the host's
  /// [renderReport] callback, so pass the **same** list to
  /// `RenderOptions.functions` there.
  final List<JetFunction> functions;

  @override
  State<JetReportWorkspace> createState() => _JetReportWorkspaceState();
}

class _JetReportWorkspaceState extends State<JetReportWorkspace> {
  /// The active mode; the workspace always opens in the designer.
  WorkspaceMode _mode = WorkspaceMode.designer;

  /// The most recent rendered report, or null before the first preview render
  /// completes. Kept across switches so re-entering preview is instant.
  RenderedReport? _report;

  /// The definition identity [_report] was rendered from; an unchanged identity
  /// on the next preview entry means the cached report is still valid — unless
  /// [didUpdateWidget] cleared it because the host's render inputs changed.
  ReportDefinition? _lastRendered;

  /// Whether a render is currently in flight (drives the loading indicator).
  bool _rendering = false;

  /// Monotonic render tag so a superseded async render cannot overwrite a newer
  /// result (mirrors the preview's own record-sequence guard).
  int _renderSeq = 0;

  void _enterPreview(ReportDefinition definition) {
    setState(() => _mode = WorkspaceMode.preview);
    if (_report != null && identical(definition, _lastRendered)) return;
    _startRender(definition);
  }

  void _enterDesigner() => setState(() => _mode = WorkspaceMode.designer);

  /// A new [JetReportWorkspace.renderReport] or [JetReportWorkspace.dataSchema]
  /// means the cached report may show data the host no longer renders (e.g.
  /// after "Select data source"), so it stops counting as current: the next
  /// preview entry re-renders, and a preview on screen re-renders now. The old
  /// pages stay visible under the loading bar meanwhile, with export and print
  /// held back (see [_buildPreviewSlot]). A render already in flight is
  /// superseded, so it cannot land afterwards and mark its old inputs current.
  @override
  void didUpdateWidget(JetReportWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.renderReport == oldWidget.renderReport &&
        widget.dataSchema == oldWidget.dataSchema) {
      return;
    }
    _lastRendered = null;
    _renderSeq++; // supersede any render in flight
    _rendering = false;
    if (_mode == WorkspaceMode.preview) {
      _startRender(widget.controller.definition);
    }
  }

  Future<void> _startRender(ReportDefinition definition) async {
    final int seq = ++_renderSeq;
    setState(() => _rendering = true);
    // Yield one frame so the loading indicator paints before a synchronous
    // render() blocks the UI thread (a zero-delay timer, not a microtask, so it
    // runs after the current frame is drawn).
    await Future<void>.delayed(Duration.zero);
    // Superseded during the yield (the inputs changed): the newer render runs
    // the host callback; running it here too would only be discarded below.
    if (!mounted || seq != _renderSeq) return;
    RenderedReport? report;
    FlutterErrorDetails? failure;
    try {
      report = await Future<RenderedReport>.sync(
          () => widget.renderReport(definition));
    } catch (error, stack) {
      failure = FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'jet_print',
        context: ErrorDescription('while rendering the report preview'),
      );
    }
    if (mounted && seq == _renderSeq) {
      setState(() {
        if (report != null) {
          _report = report;
          _lastRendered = definition;
        }
        _rendering = false;
      });
    }
    // A failed render is surfaced through Flutter's error reporting (logged in
    // debug, routed to the host's FlutterError.onError) instead of escaping as
    // an uncaught async error — and the spinner above is cleared so it never
    // hangs. The cached report/template are left intact on failure.
    if (failure != null) FlutterError.reportError(failure);
  }

  @override
  Widget build(BuildContext context) {
    return IndexedStack(
      index: _mode == WorkspaceMode.designer ? 0 : 1,
      sizing: StackFit.expand,
      children: <Widget>[
        JetReportDesigner(
          controller: widget.controller,
          dataSchema: widget.dataSchema,
          fonts: widget.fonts,
          showBuiltInFonts: widget.showBuiltInFonts,
          functions: widget.functions,
          onSaveRequested: widget.onSaveRequested,
          onOpenRequested: widget.onOpenRequested,
          onSelectDataSchema: widget.onSelectDataSchema,
          onPreviewRequested: _enterPreview,
          onError: widget.onError,
        ),
        _buildPreviewSlot(context),
      ],
    );
  }

  Widget _buildPreviewSlot(BuildContext context) {
    final bool active = _mode == WorkspaceMode.preview;
    final RenderedReport? report = _report;
    if (report == null) {
      // Before the first render completes. The animated indicator is built only
      // while preview is the active mode, so the offstage placeholder before any
      // preview never runs a perpetual ticker.
      return _LoadingScaffold(
        name: widget.controller.definition.name,
        onSwitchToDesigner: _enterDesigner,
        showIndicator: active && _rendering,
        loadingBuilder: widget.loadingBuilder,
      );
    }
    // Export and print act on the report shown, so they are offered only while
    // it is current: not during a re-render for new inputs or a new definition,
    // and not after one failed (which keeps the old pages on screen).
    final bool current =
        !_rendering && identical(_lastRendered, widget.controller.definition);
    final Widget preview = JetReportPreview(
      report: report,
      onBack: _enterDesigner,
      onExportPdf: current ? widget.onExportPdf : null,
      onPrint: current ? widget.onPrint : null,
      onError: widget.onError,
    );
    // The preview is always the first child of a Stack so its element (and its
    // cached page picture) survives a re-render toggle without remounting. When a
    // re-render is in flight over the previous report, an indicator is overlaid
    // just under the toolbar — the old pages stay visible (no blank flash).
    return Stack(
      children: <Widget>[
        preview,
        if (active && _rendering)
          Positioned(
            left: 0,
            right: 0,
            top: UnifiedTopBar.height,
            child: widget.loadingBuilder?.call(context) ?? const _LoadingBar(),
          ),
      ],
    );
  }
}

/// The preview-mode chrome shown while the first report renders: the shared
/// toolbar (so the switch-back affordance is present) over an optional loading
/// bar.
class _LoadingScaffold extends StatelessWidget {
  const _LoadingScaffold({
    required this.name,
    required this.onSwitchToDesigner,
    required this.showIndicator,
    this.loadingBuilder,
  });

  final String name;
  final VoidCallback onSwitchToDesigner;
  final bool showIndicator;
  final WidgetBuilder? loadingBuilder;

  @override
  Widget build(BuildContext context) {
    final ShadColorScheme colors = ShadTheme.of(context).colorScheme;
    return ColoredBox(
      color: colors.muted,
      child: Column(
        children: <Widget>[
          UnifiedTopBar(
            leadingIcon: LucideIcons.fileText,
            name: name,
            compactWidth: 880,
            scrollWidth: 880,
            // Preview chrome matches the designer: the mode switch goes
            // icon-only on a phone / very narrow bar.
            centerBuilder: (BuildContext context, bool veryNarrow) =>
                WorkspaceModeSwitch(
              mode: WorkspaceMode.preview,
              onSwitchRequested: onSwitchToDesigner,
              compact: veryNarrow,
            ),
            actions: (BuildContext context, bool compact, bool veryNarrow) =>
                const <Widget>[],
          ),
          const ShadSeparator.horizontal(margin: EdgeInsets.zero),
          if (showIndicator)
            loadingBuilder?.call(context) ?? const _LoadingBar(),
        ],
      ),
    );
  }
}

/// The default loading indicator: a themed indeterminate progress bar.
class _LoadingBar extends StatelessWidget {
  const _LoadingBar();

  @override
  Widget build(BuildContext context) {
    return const ShadProgress(
      key: ValueKey<String>('jet_print.workspace.loading'),
    );
  }
}
