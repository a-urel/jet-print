/// The on-screen report preview: a read-only,
/// paginated viewer over a `RenderedReport`.
///
/// WYSIWYG, non-negotiable: each page is painted by recording its
/// frame (`frameOf(page)`) through the **shared** `paintFrame` → `CanvasPainter`
/// pipeline — the identical path the designer's `DesignTimeFrameBuilder`
/// uses — and blitting the recorded picture via the designer's
/// `FrameCustomPainter`. There is no preview-specific element drawing code.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart'
    show KeyDownEvent, KeyRepeatEvent, LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../domain/geometry.dart';
import '../../rendering/engine/rendered_report.dart';
import '../../rendering/frame/page_frame.dart';
import '../../rendering/paint/canvas_painter.dart';
import '../../rendering/paint/record_page_frame.dart';
import '../../rendering/text/font_registry.dart';
import '../canvas/design_tunables.dart';
import '../canvas/frame_custom_painter.dart';
import '../canvas/zoom_math.dart';
import '../controller/view_fit_mode.dart';
import '../host_callback.dart';
import '../l10n/jet_print_localizations.dart';
import '../layout/page_nav_control.dart';
import '../layout/popover_group.dart';
import '../layout/unified_top_bar.dart';
import '../layout/workspace_mode_switch.dart';
import '../layout/zoom_control.dart';
import 'page_thumbnail_rail.dart';
import 'preview_sheet.dart';

/// Invoked with the [RenderedReport] a preview action acts on — its export or
/// print. May be async: while the returned Future runs, the action's button is
/// disabled, and a thrown error or rejected Future is routed to the widget's
/// `onError`.
typedef RenderedReportCallback = FutureOr<void> Function(RenderedReport report);

/// A read-only paginated viewer for a [RenderedReport], with a top
/// toolbar styled to match the designer.
///
/// **Host requirements.** The preview is built from `shadcn_ui` widgets and
/// reads the ambient [ShadTheme], so it needs a shadcn_ui theme above it: a
/// [ShadApp], or a [ShadTheme] inside a `MaterialApp`. It also needs
/// `JetPrintLocalizations.delegate` (and the library's supported locales),
/// exactly as `JetReportDesigner` does. Under a `MaterialApp` alone it throws
/// a [FlutterError] on its first build. A host therefore depends on
/// `shadcn_ui` itself, to import the theme widget.
///
/// ```dart
/// final RenderedReport report =
///     const JetReportEngine().renderDefinition(definition, source);
/// Widget app = ShadApp(
///   localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
///     JetPrintLocalizations.delegate,
///   ],
///   supportedLocales: JetPrintLocalizations.supportedLocales,
///   home: JetReportPreview(report: report, onBack: () => pop()),
/// );
/// ```
///
/// * **Toolbar** — the report's name titles the bar; the Designer | Preview
///   switch beside it (hidden by [showModeSwitch]) returns to the designer
///   through [onBack], with the zoom and page-navigation groups on the
///   trailing edge. Chrome is localized (en/de/tr with English
///   fallback) and keyboard/accessible-name operable.
/// * **Export & print** (012) — optional [onExportPdf]/[onPrint] callbacks
///   each add a localized toolbar action; with both null the toolbar is
///   exactly the 011 widget. The library invokes the callback and nothing
///   else — what export/print means belongs to the host.
/// * **Navigation** — previous/next buttons and the left/right arrow keys move
///   one page at a time, bounded at the first/last page; a localized
///   "page X of N" indicator sits between them.
/// * **Zoom** — the *same* zoom section as the designer: zoom out/in buttons
///   flank an editable percentage field whose dropdown offers Fit Width, Fit
///   Page and presets (the shared `ZoomControl`). Opens fit-to-width; "100%"
///   is actual size. The page re-fits on viewport resize while a sticky fit
///   mode is active, and scrolls when zoomed past the viewport.
/// * **Lazy** — pages are requested from the [RenderedReport] on demand, so
///   showing the first page never builds the rest.
/// * **WYSIWYG** — the current page paints through the same pipeline as the
///   design surface, so what is previewed is what was designed.
class JetReportPreview extends StatefulWidget {
  /// Creates a preview over [report], opening at [initialPage] (clamped to
  /// the report's page range). [onBack] enables the Designer segment of the
  /// toolbar's Designer | Preview switch.
  const JetReportPreview({
    super.key,
    required this.report,
    this.initialPage = 0,
    this.showThumbnails = true,
    this.showModeSwitch = true,
    this.onBack,
    this.onExportPdf,
    this.onPrint,
    this.onError,
    this.onRename,
  });

  /// The rendered report to display.
  final RenderedReport report;

  /// The zero-based page to open at; values outside `[0, pageCount)` are
  /// clamped.
  final int initialPage;

  /// Whether the page-thumbnail rail is open when the preview first builds
  /// (044). Like [initialPage] this is an **initial value**: the user's later
  /// toggling wins, and a host rebuild never yanks the rail back.
  ///
  /// The rail is auto-hidden on first build when the body is narrower than
  /// 700 logical pixels, so a phone opens on the page itself; the toolbar
  /// toggle still opens it at any width.
  final bool showThumbnails;

  /// Whether the toolbar shows the Designer | Preview switch. Defaults to
  /// `true`. Set `false` for a preview used on its own, with no designer to switch
  /// to; [onBack] is then never invoked.
  final bool showModeSwitch;

  /// Invoked when the user selects Designer in the toolbar's Designer | Preview
  /// switch (e.g. to return to the designer). Null ⇒ that segment renders
  /// disabled; pass [showModeSwitch] `false` to hide the switch.
  final VoidCallback? onBack;

  /// Invoked with [report] when the user triggers the toolbar's export action.
  /// Null ⇒ no export action is shown (the toolbar is otherwise unchanged).
  ///
  /// The library only invokes the callback — what "export" means (a save
  /// dialog, a share sheet, an upload) is a host concern; hosts typically call
  /// `JetReportExporter.toPdf` with the report they receive. While a returned
  /// Future runs, the export button is disabled, so a second tap cannot start
  /// a second export; a failure goes to [onError].
  final RenderedReportCallback? onExportPdf;

  /// Invoked with [report] when the user triggers the toolbar's print action.
  /// Null ⇒ no print action is shown.
  ///
  /// Hosts typically delegate to `JetReportPrinter.printReport` with the
  /// report they receive; the library itself performs no I/O here. Busy state
  /// and failures behave as for [onExportPdf].
  final RenderedReportCallback? onPrint;

  /// Invoked when [onExportPdf] or [onPrint] throws, synchronously or via a
  /// rejected Future. Null ⇒ the error propagates: a synchronous throw is
  /// rethrown and a rejected Future reaches the zone, as an un-awaited Future
  /// would — never silently swallowed.
  final ReportErrorCallback? onError;

  /// Reserved hook for renaming the report from the preview. The
  /// preview no longer surfaces an inline-rename affordance in its toolbar — the
  /// host drives renaming from its own UI — but this callback stays available so
  /// a host can wire it to the same `controller.rename` that backs the designer.
  final ValueChanged<String>? onRename;

  @override
  State<JetReportPreview> createState() => _JetReportPreviewState();
}

/// The preview's host actions, each with its own busy state.
enum _PreviewAction { export, print }

class _JetReportPreviewState extends State<JetReportPreview> {
  /// The actions whose callback's Future is still running; each one's button is
  /// disabled until it settles.
  final Set<_PreviewAction> _busy = <_PreviewAction>{};

  /// Runs a host [action] on the shown report through the shared host-callback
  /// policy, holding [kind] busy while a returned Future runs.
  ///
  /// The busy check here, not only the disabled button, is what stops a second
  /// activation: the button rebuilds disabled on the next frame, and two taps
  /// delivered before it would both reach this method.
  void _runAction(_PreviewAction kind, RenderedReportCallback action) {
    if (_busy.contains(kind)) return;
    final Future<void>? pending =
        runHostCallback(() => action(widget.report), widget.onError);
    if (pending == null) return;
    setState(() => _busy.add(kind));
    pending.whenComplete(() {
      if (mounted) setState(() => _busy.remove(kind));
    });
  }

  /// Absolute zoom: `1.0` == 100% == actual size, bounded by the shared
  /// [kMinZoom]/[kMaxZoom] so the preview and designer agree. Manual zoom is a
  /// straight multiplier on this; fit modes compute it from the viewport.
  double _viewScale = 1.0;

  /// The active sticky fit mode. Defaults to fit-to-width (matching the designer
  /// and preserving the preview's prior "opens fit-to-width" behaviour). While
  /// [JetViewFitMode.width]/[JetViewFitMode.page] the page re-fits on viewport
  /// resize; any manual zoom clears it to [JetViewFitMode.none].
  JetViewFitMode _fitMode = JetViewFitMode.width;

  /// The manual zoom step (×/÷ per zoom-in/out press), matching the designer.
  static const double _zoomStep = 1.25;

  /// Fit bookkeeping (mirrors the canvas): [_fitRequest] is bumped on every
  /// explicit fit pick so re-picking the active mode still re-fits;
  /// [_appliedFitRequest]/[_lastFitViewport] guard against redundant fits, and
  /// [_viewInitialized] gates the first-load fit.
  int _fitRequest = 0;
  int _appliedFitRequest = -1;
  Size? _lastFitViewport;
  bool _viewInitialized = false;

  /// Guards the one-shot screen-width-based default-zoom decision (desktop opens
  /// at 100%, phones fit to width). Resolved on the first [didChangeDependencies]
  /// where MediaQuery is available.
  bool _defaultZoomResolved = false;

  /// Whether the thumbnail rail is currently open. Seeded from
  /// [JetReportPreview.showThumbnails] and then owned by the user's toggling.
  late bool _showThumbnails = widget.showThumbnails;

  /// Guards the one-shot narrow-viewport decision, mirroring
  /// [_defaultZoomResolved]: the breakpoint may only *hide* the rail on first
  /// build, never open one the host asked to keep shut.
  bool _thumbnailDefaultResolved = false;

  /// Below this body width the rail is hidden on first build. Sits above the
  /// 600 px golden surfaces and below the toolbar's 960 px scroll breakpoint.
  static const double _thumbnailAutoHideWidth = 700;

  /// Fonts shared between frame recording (the painter resolves glyph bytes
  /// here) and the measurement already baked into the frame, so a glyph is
  /// drawn with the same variant it was measured with. Read off the carried
  /// `RenderedReport` (022) — the registry the engine measured with, including
  /// any host fonts — never a freshly default-only build.
  FontRegistry get _fonts => fontsOf(widget.report);

  late int _index;

  /// The name shown in the toolbar, taken from the immutable
  /// [RenderedReport.title]; re-seeded whenever the host hands in a fresh report
  /// (e.g. after a rename + re-render).
  late String _displayedName;

  /// The current page's recorded picture, or null while recording is
  /// in-flight (the page box keeps its size; content appears when ready).
  ui.Picture? _picture;

  /// Guards against an out-of-order async record overwriting a newer page.
  int _recordSeq = 0;

  int get _pageCount => widget.report.pageCount;

  PageFrame get _frame => frameOf(widget.report.pageAt(_index));

  /// Shared across the toolbar popovers (page-jump + zoom) so opening one closes
  /// the other — at most one toolbar dropdown is open at a time.
  final PopoverGroup _popovers = PopoverGroup();

  @override
  void initState() {
    super.initState();
    _index = widget.initialPage.clamp(0, _pageCount - 1);
    _displayedName = widget.report.title;
    _record();
  }

  @override
  void didUpdateWidget(JetReportPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.report, widget.report)) {
      _index = _index.clamp(0, _pageCount - 1);
      // A fresh report (e.g. the host re-rendered after a rename) re-seeds the
      // displayed name from its title.
      _displayedName = widget.report.title;
      _record();
    }
  }

  @override
  void dispose() {
    _popovers.dispose();
    _picture?.dispose();
    super.dispose();
  }

  /// Records the current page's frame into a blittable picture through the
  /// shared `paintFrame` → [CanvasPainter] path (async: font load / image
  /// decode happen in `prepare`).
  Future<void> _record() async {
    final int seq = ++_recordSeq;
    final PageFrame frame = _frame;
    final ui.Picture picture = await recordPageFrame(frame, _fonts);
    if (!mounted || seq != _recordSeq) {
      picture.dispose();
      return;
    }
    setState(() {
      _picture?.dispose();
      _picture = picture;
    });
  }

  void _goTo(int index) {
    if (index < 0 || index >= _pageCount || index == _index) return;
    setState(() => _index = index);
    _record();
  }

  /// Manual zoom: set the absolute [scale] (clamped) and drop the sticky fit
  /// mode, so the page no longer re-fits on resize. Mirrors the controller's
  /// `_manualZoom`. Zoom only rescales the already-recorded picture
  /// ([FrameCustomPainter] keys its repaint on the scale), so no re-record.
  void _manualZoom(double scale) {
    setState(() {
      _fitMode = JetViewFitMode.none;
      _viewScale = scale.clamp(kMinZoom, kMaxZoom);
    });
  }

  void _zoomIn() => _manualZoom(_viewScale * _zoomStep);

  void _zoomOut() => _manualZoom(_viewScale / _zoomStep);

  /// Sets the zoom to [percent] % (e.g. 130 → 1.30); manual, so the fit clears.
  void _setZoomPercent(double percent) => _manualZoom(percent / 100);

  /// Selects a sticky fit [mode] and requests a re-fit (computed in the
  /// `LayoutBuilder`, which owns the viewport).
  void _setFitMode(JetViewFitMode mode) {
    setState(() {
      _fitMode = mode;
      _fitRequest++;
    });
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight ||
        event.logicalKey == LogicalKeyboardKey.pageDown) {
      _goTo(_index + 1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
        event.logicalKey == LogicalKeyboardKey.pageUp) {
      _goTo(_index - 1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// The preview's right-slot actions: the page-navigation group
  /// first, then export / print (each only when its callback is wired), then the
  /// zoom group. The buttons are already icon-only and the zoom control is a
  /// compact label + popup, so [compact] and [veryNarrow] are unused here (the
  /// whole group stays on the bar at every width).
  List<Widget> _toolbarActions(
      BuildContext context, bool compact, bool veryNarrow) {
    final JetPrintLocalizations l10n = JetPrintLocalizations.of(context);

    return <Widget>[
      // Thumbnail rail toggle (044) — leading, because it changes what the rest
      // of the page-navigation group operates on.
      _ToolbarButton(
        buttonKey: const ValueKey<String>('jet_print.preview.thumbnails'),
        icon: LucideIcons.panelLeft,
        label: _showThumbnails
            ? l10n.previewHideThumbnails
            : l10n.previewShowThumbnails,
        active: _showThumbnails,
        onPressed: () => setState(() => _showThumbnails = !_showThumbnails),
      ),
      const _Divider(),
      // Page-navigation group — prev / "page X of N" / next. Placed FIRST in the
      // toolbar so page selection is the leading control on both the wide and the
      // narrow (scrolling) bar.
      _ToolbarButton(
        buttonKey: const ValueKey<String>('jet_print.preview.prev'),
        icon: LucideIcons.chevronLeft,
        label: l10n.previewPreviousPage,
        onPressed: _index > 0 ? () => _goTo(_index - 1) : null,
      ),
      // The indicator doubles as a dropdown: First / Last page + "Go to page".
      PageNavControl(
        pageIndex: _index,
        pageCount: _pageCount,
        onGoTo: _goTo,
        popoverGroup: _popovers,
      ),
      _ToolbarButton(
        buttonKey: const ValueKey<String>('jet_print.preview.next'),
        icon: LucideIcons.chevronRight,
        label: l10n.previewNextPage,
        onPressed: _index < _pageCount - 1 ? () => _goTo(_index + 1) : null,
      ),
      const _Divider(),
      // Artifact actions — export / print: each appears only when
      // its callback is wired; with both null the group is absent (011 parity).
      if (widget.onExportPdf != null || widget.onPrint != null) ...<Widget>[
        if (widget.onExportPdf != null)
          _ToolbarButton(
            buttonKey: const ValueKey<String>('jet_print.preview.export'),
            icon: LucideIcons.fileDown,
            label: l10n.previewExport,
            onPressed: _busy.contains(_PreviewAction.export)
                ? null
                : () => _runAction(_PreviewAction.export, widget.onExportPdf!),
          ),
        if (widget.onPrint != null)
          _ToolbarButton(
            buttonKey: const ValueKey<String>('jet_print.preview.print'),
            icon: LucideIcons.printer,
            label: l10n.previewPrint,
            onPressed: _busy.contains(_PreviewAction.print)
                ? null
                : () => _runAction(_PreviewAction.print, widget.onPrint!),
          ),
        const _Divider(),
      ],
      // Zoom group — the SAME section as the designer: out / "X%" label+popup
      // (Fit Width / Fit Page / presets / direct-entry field) / in. The buttons
      // clamp silently (no disable), matching the designer.
      _ToolbarButton(
        buttonKey: const ValueKey<String>('jet_print.preview.zoomOut'),
        icon: LucideIcons.zoomOut,
        label: l10n.actionZoomOutTooltip,
        onPressed: _zoomOut,
      ),
      // The zoom control is a compact label + popup, so it stays on the bar at
      // every width (matching the designer and PageNavControl).
      ZoomControl(
        viewScale: _viewScale,
        fitMode: _fitMode,
        onPercent: _setZoomPercent,
        onFit: _setFitMode,
        keyPrefix: 'jet_print.preview',
        popoverGroup: _popovers,
      ),
      _ToolbarButton(
        buttonKey: const ValueKey<String>('jet_print.preview.zoomIn'),
        icon: LucideIcons.zoomIn,
        label: l10n.actionZoomInTooltip,
        onPressed: _zoomIn,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final JetPrintLocalizations l10n = JetPrintLocalizations.of(context);
    final ShadThemeData theme = ShadTheme.of(context);
    final ShadColorScheme colors = theme.colorScheme;

    return Focus(
      autofocus: true,
      onKeyEvent: _onKeyEvent,
      child: ColoredBox(
        color: colors.muted,
        child: Column(
          children: <Widget>[
            // --- Top toolbar (017): the report name (leading) + the
            // Designer|Preview mode switch (center) are the shared shell's own
            // regions, positionally identical to the designer. The
            // right slot carries the preview's own export/print, zoom and
            // page-navigation groups. The old standalone back button is
            // folded into the switch's Designer segment, which emits the
            // existing onBack switch request. ---
            UnifiedTopBar(
              // The leading glyph names the report document, identical to the
              // designer's leading icon so the shared region matches in both
              // modes (the preview/inspect cue now lives on the mode switch).
              leadingIcon: LucideIcons.fileText,
              name: _displayedName,
              // The preview's actions are already icon-only and the name
              // ellipsizes to fit; below this width the thumbnail toggle +
              // divider, export/print + zoom + page-nav groups plus the
              // labelled mode switch no longer fit in the longest locale
              // (de/tr), so the whole bar scrolls instead of overflowing (the
              // `compact` flag is unused by the preview). 960 (raised from an
              // earlier 880, then 920), measured per-locale with the widest
              // action row (both artifact actions wired, plus the 044
              // thumbnail toggle + its divider), by widening a failing width
              // until the RenderFlex overflow disappeared: English needs
              // 887px of content width, Turkish needs less (no overflow found
              // down to 834px), but German — whose longer mode-switch segment
              // labels and always-visible "Seite X von Y" page indicator both
              // add width the other two locales don't — needs 929px. 960
              // leaves a margin above the binding (German) breakeven, not
              // just the English one.
              compactWidth: 960,
              scrollWidth: 960,
              // The preview's mode switch matches the designer: icon-only on a
              // phone / very narrow bar, labelled otherwise.
              centerBuilder: !widget.showModeSwitch
                  ? null
                  : (BuildContext context, bool veryNarrow) =>
                      WorkspaceModeSwitch(
                        mode: WorkspaceMode.preview,
                        onSwitchRequested: widget.onBack,
                        compact: veryNarrow,
                      ),
              actions: _toolbarActions,
            ),
            const ShadSeparator.horizontal(margin: EdgeInsets.zero),
            // --- The page, sized fit-to-width times the zoom factor: centered
            // when it fits, scrolling vertically (always when taller) and
            // horizontally (when zoomed past the viewport). ---
            Expanded(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints body) {
                  // One-shot narrow default, mirroring the zoom default just
                  // below: a plain field write (no setState), consumed by this
                  // same build for the body Row below. The toolbar, however,
                  // was already built earlier in this same frame (it's a
                  // sibling higher up the Column, and this LayoutBuilder only
                  // resolves during layout, after the build phase) — so it
                  // still shows the pre-one-shot (`true`) toggle state. A
                  // mounted-guarded post-frame setState repaints it with the
                  // resolved value; the plain write above is kept exactly as
                  // the `_defaultZoomResolved` precedent does it, this only
                  // adds the repaint that value needs to actually reach the
                  // toolbar.
                  if (!_thumbnailDefaultResolved) {
                    _thumbnailDefaultResolved = true;
                    if (body.maxWidth < _thumbnailAutoHideWidth) {
                      _showThumbnails = false;
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) setState(() {});
                      });
                    }
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (_showThumbnails) ...<Widget>[
                        PageThumbnailRail(
                          report: widget.report,
                          currentIndex: _index,
                          onSelect: _goTo,
                        ),
                        const ShadSeparator.vertical(margin: EdgeInsets.zero),
                      ],
                      Expanded(
                        child: Semantics(
                          container: true,
                          label: l10n.previewFitToWidth,
                          child: LayoutBuilder(
                            builder: (BuildContext context,
                                BoxConstraints constraints) {
                              const double pad = 16;
                              final PageFrame frame = _frame;
                              final Size viewport = Size(
                                  constraints.maxWidth, constraints.maxHeight);
                              final JetSize content =
                                  JetSize(frame.page.width, frame.page.height);

                              // Default zoom by the page-area width, decided once: a
                              // desktop-class viewport opens at 100% (actual size); a
                              // phone-class one keeps the fit-to-width default. The width
                              // is read from the live viewport (not MediaQuery) so it
                              // tracks the real render area. Plain field writes (no
                              // setState) — consumed by the fit handshake just below.
                              if (!_defaultZoomResolved) {
                                _defaultZoomResolved = true;
                                if (defaultFitForScreenWidth(viewport.width) ==
                                    JetViewFitMode.none) {
                                  _fitMode = JetViewFitMode.none;
                                  _viewScale = 1.0;
                                  _viewInitialized = true;
                                }
                              }

                              // Re-fit OFF the build path (it mutates state) on first
                              // load, on an explicit fit pick, or when the viewport
                              // changes — but ONLY while a fit mode is active, so a manual
                              // zoom (or the desktop 100% default, mode == none) is left
                              // alone. The designer canvas's handshake (design_canvas.dart).
                              final bool fitActive =
                                  _fitMode != JetViewFitMode.none;
                              final bool viewportChanged =
                                  _lastFitViewport != viewport;
                              if (fitActive &&
                                  (!_viewInitialized ||
                                      _fitRequest != _appliedFitRequest ||
                                      viewportChanged)) {
                                WidgetsBinding.instance
                                    .addPostFrameCallback((_) {
                                  if (!mounted) return;
                                  setState(() {
                                    _viewInitialized = true;
                                    _appliedFitRequest = _fitRequest;
                                    _lastFitViewport = viewport;
                                    _viewScale = _fitMode == JetViewFitMode.page
                                        ? fitPageScale(content, viewport, pad)
                                        : fitWidthScale(content, viewport, pad);
                                  });
                                });
                              }

                              final double scale = _viewScale;
                              final double pageWidth = frame.page.width * scale;
                              final double pageHeight =
                                  frame.page.height * scale;
                              // The horizontal scroll content is at least as wide as the
                              // viewport, so the page centers when it fits and scrolls
                              // once zoomed past fit.
                              final double contentWidth =
                                  math.max(pageWidth + 2 * pad, viewport.width);
                              return SingleChildScrollView(
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: SizedBox(
                                    width: contentWidth,
                                    child: Padding(
                                      padding: const EdgeInsets.all(pad),
                                      child: Align(
                                        alignment: Alignment.topCenter,
                                        child: Container(
                                          key: const ValueKey<String>(
                                              'jet_print.preview.page'),
                                          width: pageWidth,
                                          height: pageHeight,
                                          decoration: BoxDecoration(
                                            color: previewSheetColor(
                                                theme.brightness),
                                            border: Border.all(
                                                color: colors.border),
                                          ),
                                          child: CustomPaint(
                                            painter: FrameCustomPainter(
                                              picture: _picture,
                                              scale: scale,
                                              revision: _index,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A short vertical rule with horizontal breathing room, fencing the toolbar
/// title off from the navigation group (mirrors the designer top bar's
/// `_Divider`).
class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 4),
      child: SizedBox(
        height: 22,
        child: ShadSeparator.vertical(margin: EdgeInsets.zero),
      ),
    );
  }
}

/// A preview toolbar button: tooltip + accessible name over a ghost icon
/// button; renders disabled (null `onPressed`) at its action's bounds (e.g. a
/// nav button at the first/last page, or zoom at its min/max).
class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.active = false,
  });

  final Key? buttonKey;
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  /// Whether the button's toggle is on; shadcn has no toggle icon button, so
  /// the on-state uses the filled `secondary` variant and the off-state the
  /// usual ghost.
  final bool active;

  @override
  Widget build(BuildContext context) {
    final Widget button = active
        ? ShadIconButton.secondary(
            key: buttonKey,
            icon: Icon(icon, size: 16),
            width: 32,
            height: 32,
            padding: EdgeInsets.zero,
            onPressed: onPressed,
          )
        : ShadIconButton.ghost(
            key: buttonKey,
            icon: Icon(icon, size: 16),
            width: 32,
            height: 32,
            padding: EdgeInsets.zero,
            onPressed: onPressed,
          );

    return ShadTooltip(
      // shadcn_ui's touch "tap-to-peek" affordance means the very tap that
      // fires [onPressed] also flips this tooltip open, so its floating copy
      // of the label can be on-screen at the same time as the button's own
      // accessible name. Excluded from semantics: the wrapping [Semantics]
      // below is the button's one authoritative accessible name,
      // so the hover-only popup text must not register a second, duplicate
      // node under the same label.
      builder: (BuildContext context) => ExcludeSemantics(child: Text(label)),
      child: MergeSemantics(
        child: Semantics(
          label: label,
          button: true,
          child: button,
        ),
      ),
    );
  }
}
