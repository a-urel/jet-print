// JetReportPreview widget.
//
// Black-box: this test stands in for an external consumer and imports only the
// public entry point (enforced by encapsulation_test.dart). It covers bounded
// prev/next navigation, the "page X of N" indicator, fit-to-width sizing,
// keyboard operation, and accessible names. WYSIWYG parity with the designer
// surface (the shared paint pipeline) is pinned by the rendered-invoice
// goldens.
import 'dart:async';

// Deprecated since Flutter 3.47; why it stays: AGENTS.md, Traps.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' show MaterialApp;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

// 200x100 page, 10pt margins -> 80pt body; 30pt detail bands -> 2 rows/page.
const PageFormat _page =
    PageFormat(width: 200, height: 100, margins: JetEdgeInsets.all(10));

const Key _prevKey = ValueKey<String>('jet_print.preview.prev');
const Key _nextKey = ValueKey<String>('jet_print.preview.next');
const Key _pageKey = ValueKey<String>('jet_print.preview.page');

ReportDefinition _definition() => const ReportDefinition(
      name: 'Quarterly Report',
      page: _page,
      body: ReportBody(
        root: DetailScope(
          id: 'root',
          children: <ScopeNode>[
            BandNode(Band(
              id: 'root/c0',
              type: BandType.detail,
              height: 30,
              elements: <ReportElement>[
                TextElement(
                  id: 'name',
                  bounds: JetRect(x: 0, y: 0, width: 180, height: 16),
                  text: 'name',
                  expression: r'$F{name}',
                ),
              ],
            )),
          ],
        ),
      ),
    );

/// A three-page report (6 rows, 2 per page) rendered via the public engine.
RenderedReport _report() => const JetReportEngine().renderDefinition(
      _definition(),
      JetInMemoryDataSource(<Map<String, Object?>>[
        for (int i = 0; i < 6; i++) <String, Object?>{'name': 'row $i'},
      ]),
    );

// --- Unified-toolbar mode switch. In the preview shell the
// Designer segment replaces the old standalone back button; selecting it emits
// the existing onBack switch request. ---
const Key _modeSwitchKey = ValueKey<String>('jet_print.toolbar.modeSwitch');
const Key _modeDesignerKey =
    ValueKey<String>('jet_print.toolbar.mode.designer');
const Key _modePreviewKey = ValueKey<String>('jet_print.toolbar.mode.preview');

ShadButtonVariant _segmentVariant(WidgetTester tester, Key key) =>
    tester.widget<ShadButton>(find.byKey(key)).variant;

bool _segmentDisabled(WidgetTester tester, Key key) =>
    tester.widget<ShadButton>(find.byKey(key)).onPressed == null;

const Key _zoomInKey = ValueKey<String>('jet_print.preview.zoomIn');
const Key _zoomOutKey = ValueKey<String>('jet_print.preview.zoomOut');
const Key _zoomLevelKey =
    ValueKey<String>('jet_print.preview.action.zoomLevel');
const Key _zoomCaretKey = ValueKey<String>('jet_print.preview.zoom.menuToggle');
const Key _fitWidthKey = ValueKey<String>('jet_print.preview.zoom.fitWidth');
const Key _fitPageKey = ValueKey<String>('jet_print.preview.zoom.fitPage');

const Key _exportKey = ValueKey<String>('jet_print.preview.export');
const Key _printKey = ValueKey<String>('jet_print.preview.print');

Future<void> _pumpPreview(
  WidgetTester tester, {
  RenderedReport? report,
  int initialPage = 0,
  Size size = const Size(800, 600),
  bool showModeSwitch = true,
  VoidCallback? onBack,
  RenderedReportCallback? onExportPdf,
  RenderedReportCallback? onPrint,
  ReportErrorCallback? onError,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(ShadApp(
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
      JetPrintLocalizations.delegate,
    ],
    supportedLocales: JetPrintLocalizations.supportedLocales,
    home: JetReportPreview(
      report: report ?? _report(),
      initialPage: initialPage,
      showModeSwitch: showModeSwitch,
      onBack: onBack,
      onExportPdf: onExportPdf,
      onPrint: onPrint,
      onError: onError,
    ),
  ));
  await tester.pumpAndSettle();
}

/// Focuses the button identified by [key] via its internal focus node (the
/// icon sits inside the button's `Focus`), then activates it with [trigger].
Future<void> _activateWithKeyboard(
    WidgetTester tester, Key key, LogicalKeyboardKey trigger) async {
  final Element icon = tester.element(
      find.descendant(of: find.byKey(key), matching: find.byType(Icon)));
  Focus.of(icon).requestFocus();
  await tester.pump();
  await tester.sendKeyEvent(trigger);
  await tester.pumpAndSettle();
}

/// Opens the zoom dropdown (scrolling its trigger into view on a narrow bar).
Future<void> _openZoomMenu(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(_zoomCaretKey));
  await tester.tap(find.byKey(_zoomCaretKey));
  await tester.pumpAndSettle();
}

/// Picks a fit mode from the zoom dropdown — explicit, since the on-load default
/// is now screen-width-dependent (desktop opens at 100%, phones fit to width).
Future<void> _pickFit(WidgetTester tester, Key fitKey) async {
  await _openZoomMenu(tester);
  await tester.tap(find.byKey(fitKey));
  await tester.pumpAndSettle();
}

void main() {
  // The class dartdoc and the README Quickstart both state this requirement;
  // these pin it, so a change to it fails here rather than leaving them wrong.
  group('host requirements', () {
    testWidgets('throws on its first build without a shadcn_ui theme above it',
        (WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          JetPrintLocalizations.delegate,
        ],
        supportedLocales: JetPrintLocalizations.supportedLocales,
        home: JetReportPreview(report: _report()),
      ));
      expect(
        tester.takeException(),
        isA<FlutterError>().having(
            (FlutterError e) => e.message, 'message', contains('ShadTheme')),
      );
    });

    testWidgets('builds in a MaterialApp given a ShadTheme above it',
        (WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          JetPrintLocalizations.delegate,
        ],
        supportedLocales: JetPrintLocalizations.supportedLocales,
        home: ShadTheme(
          data: ShadThemeData(),
          child: JetReportPreview(report: _report()),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Page 1 of 3'), findsOneWidget);
    });
  });

  testWidgets('shows the first page with a correct "page X of N" indicator',
      (WidgetTester tester) async {
    await _pumpPreview(tester);
    // The top toolbar titles itself with the report's name.
    expect(find.text('Quarterly Report'), findsOneWidget);
    expect(find.text('Page 1 of 3'), findsOneWidget);
    expect(find.byKey(_pageKey), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(_pageKey),
        matching: find.byType(CustomPaint),
      ),
      findsOneWidget,
      reason: 'the page paints through a CustomPaint over the rendered frame',
    );
  });

  testWidgets(
      'the toolbar does not overflow at the original regression width, with '
      'both artifact actions wired (regression: the thumbnail toggle + '
      "divider added ~40px that the old 880px threshold didn't leave room "
      'for)', (WidgetTester tester) async {
    // 900 (content 884px, after the bar's 16px padding) is the exact width
    // that used to overflow by 3px; 884 and 920 bracket it. All three are
    // comfortably below the CURRENT (960px) threshold, so this only proves
    // the scrolling branch — structurally overflow-proof — handles them; it
    // is kept as a regression pin for the original bug, not as coverage of
    // the wide (non-scrolling) branch. See the next test for that.
    for (final double width in <double>[884, 900, 920]) {
      await _pumpPreview(
        tester,
        size: Size(width, 700),
        onExportPdf: (RenderedReport _) {},
        onPrint: (RenderedReport _) {},
      );
      expect(tester.takeException(), isNull,
          reason: 'width ${width}px should not overflow the toolbar');
    }
  });

  testWidgets(
      'the wide (non-scrolling) toolbar branch fits at and above its own '
      'threshold (English)', (WidgetTester tester) async {
    // The bug this threshold guards against only reaches the wide,
    // non-scrolling `Row` branch (unified_top_bar.dart) at content widths AT
    // OR ABOVE the threshold — a SingleChildScrollView, used below it,
    // structurally cannot overflow. Content width = window width minus the
    // bar's 16px horizontal padding, so a content width of 960 is a 976px
    // window.
    //
    // English's empirically measured wide-branch breakeven content width is
    // 887px, well under the 960 threshold. German (929px measured — the
    // binding locale) and Turkish get their OWN isolated test files —
    // preview_toolbar_width_de_test.dart / _tr_test.dart — per this project's
    // one-isolate-per-non-English-locale convention (switching between two
    // non-English locales within a single test isolate can leave the later
    // tree unbuilt); the German file also pins the exact width (content
    // 920px) that overflowed by 9px before this threshold was raised.
    //
    // 976 -> content 960, exactly at the threshold (the boundary the wide
    // branch is entered on); 981 -> content 965, just above it; 1016 ->
    // content 1000, comfortably above.
    for (final double windowWidth in <double>[976, 981, 1016]) {
      await _pumpPreview(
        tester,
        size: Size(windowWidth, 700),
        onExportPdf: (RenderedReport _) {},
        onPrint: (RenderedReport _) {},
      );
      expect(tester.takeException(), isNull,
          reason: 'window ${windowWidth}px (content ${windowWidth - 16}px) '
              'should not overflow the wide toolbar branch');
    }
  });

  testWidgets('next/prev navigate one page at a time, bounded at the ends',
      (WidgetTester tester) async {
    // Wide enough that the 017 mode switch + viewing actions fit without the
    // toolbar entering its horizontal-scroll regime (< 960 px), so the
    // page-navigation buttons stay on-screen and tappable.
    await _pumpPreview(tester, size: const Size(1000, 600));

    // Bounded at the first page: prev is disabled.
    expect(
        tester.widget<ShadIconButton>(find.byKey(_prevKey)).onPressed, isNull);

    await tester.tap(find.byKey(_nextKey));
    await tester.pumpAndSettle();
    expect(find.text('Page 2 of 3'), findsOneWidget);

    await tester.tap(find.byKey(_nextKey));
    await tester.pumpAndSettle();
    expect(find.text('Page 3 of 3'), findsOneWidget);

    // Bounded at the last page: next is disabled and tapping does nothing.
    expect(
        tester.widget<ShadIconButton>(find.byKey(_nextKey)).onPressed, isNull);
    await tester.tap(find.byKey(_nextKey), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Page 3 of 3'), findsOneWidget);

    await tester.tap(find.byKey(_prevKey));
    await tester.pumpAndSettle();
    expect(find.text('Page 2 of 3'), findsOneWidget);
  });

  testWidgets('initialPage opens the requested page (clamped to range)',
      (WidgetTester tester) async {
    await _pumpPreview(tester, initialPage: 2);
    expect(find.text('Page 3 of 3'), findsOneWidget);
  });

  testWidgets(
      'the page-indicator dropdown jumps to first / last / a typed page',
      (WidgetTester tester) async {
    const Key toggle = ValueKey<String>('jet_print.preview.page.menuToggle');
    await _pumpPreview(tester, size: const Size(1000, 600));

    // Last page via the dropdown.
    await tester.tap(find.byKey(toggle));
    await tester.pumpAndSettle();
    await tester
        .tap(find.byKey(const ValueKey<String>('jet_print.preview.page.last')));
    await tester.pumpAndSettle();
    expect(find.text('Page 3 of 3'), findsOneWidget);

    // A typed page number jumps directly (1-based input -> 0-based page).
    await tester.tap(find.byKey(toggle));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey<String>('jet_print.preview.page.gotoField')),
        '2');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Page 2 of 3'), findsOneWidget);

    // First page via the dropdown.
    await tester.tap(find.byKey(toggle));
    await tester.pumpAndSettle();
    await tester.tap(
        find.byKey(const ValueKey<String>('jet_print.preview.page.first')));
    await tester.pumpAndSettle();
    expect(find.text('Page 1 of 3'), findsOneWidget);
  });

  testWidgets('opening the zoom popup closes the open page-jump popup',
      (WidgetTester tester) async {
    await _pumpPreview(tester, size: const Size(1000, 600));

    // Open the page-jump dropdown — its items are visible.
    await tester.tap(find
        .byKey(const ValueKey<String>('jet_print.preview.page.menuToggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('jet_print.preview.page.first')),
        findsOneWidget);

    // Open the zoom dropdown — the page-jump popup must close (shared group).
    await tester.tap(find.byKey(_zoomCaretKey));
    await tester.pumpAndSettle();
    expect(find.byKey(_fitWidthKey), findsOneWidget,
        reason: 'the zoom popup is now open');
    expect(find.byKey(const ValueKey<String>('jet_print.preview.page.first')),
        findsNothing,
        reason: 'opening the zoom popup evicts the page-jump popup');
  });

  testWidgets(
      'fit-to-width: the page fills the available width at the page '
      'aspect ratio', (WidgetTester tester) async {
    await _pumpPreview(tester, size: const Size(700, 500));
    // Desktop opens at 100% now; pick Fit Width to exercise the fit.
    await _pickFit(tester, _fitWidthKey);
    final Size pageSize = tester.getSize(find.byKey(_pageKey));
    expect(pageSize.height / pageSize.width,
        moreOrLessEquals(_page.height / _page.width, epsilon: 0.01));
    // Fit-to-width: the page tracks the viewport width (minus fixed chrome
    // padding), substantially wider than any fixed-size fallback.
    expect(pageSize.width, greaterThan(500));
  });

  testWidgets('arrow keys navigate (keyboard-operable)',
      (WidgetTester tester) async {
    await _pumpPreview(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('Page 2 of 3'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(find.text('Page 1 of 3'), findsOneWidget);
    // Bounded: arrow-left on the first page stays on the first page.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(find.text('Page 1 of 3'), findsOneWidget);
  });

  testWidgets('nav controls carry accessible names',
      (WidgetTester tester) async {
    await _pumpPreview(tester);
    expect(find.bySemanticsLabel('Next page'), findsOneWidget);
    expect(find.bySemanticsLabel('Previous page'), findsOneWidget);
  });

  testWidgets('a single-page report disables both nav buttons',
      (WidgetTester tester) async {
    final RenderedReport report = const JetReportEngine().renderDefinition(
      _definition(),
      JetInMemoryDataSource(<Map<String, Object?>>[
        <String, Object?>{'name': 'only'},
      ]),
    );
    await _pumpPreview(tester, report: report);
    expect(find.text('Page 1 of 1'), findsOneWidget);
    expect(
        tester.widget<ShadIconButton>(find.byKey(_prevKey)).onPressed, isNull);
    expect(
        tester.widget<ShadIconButton>(find.byKey(_nextKey)).onPressed, isNull);
  });

  testWidgets(
      'an unnamed report shows the shared "Untitled report" placeholder (017)',
      (WidgetTester tester) async {
    // The unified shell renders one placeholder in both modes (parity)
    // — the designer's reportTitlePlaceholder, not the old preview-only label.
    final RenderedReport report = const JetReportEngine().renderDefinition(
      const ReportDefinition(
        name: '',
        page: _page,
        body: ReportBody(
          root: DetailScope(
            id: 'root',
            children: <ScopeNode>[
              BandNode(Band(id: 'root/c0', type: BandType.detail, height: 30)),
            ],
          ),
        ),
      ),
      JetInMemoryDataSource(<Map<String, Object?>>[<String, Object?>{}]),
    );
    await _pumpPreview(tester, report: report);
    final Text nameText = tester.widget<Text>(
        find.byKey(const ValueKey<String>('jet_print.toolbar.name')));
    expect(nameText.data, 'Untitled report');
  });

  // the preview hosts the same two-segment mode switch. Preview
  // is the active segment; selecting Designer emits the existing onBack switch
  // request (the standalone back button is gone, folded into the switch).
  group('mode switch', () {
    testWidgets('renders the two-segment switch with Preview active', (
      WidgetTester tester,
    ) async {
      await _pumpPreview(tester, onBack: () {});
      expect(find.byKey(_modeDesignerKey), findsOneWidget);
      expect(find.byKey(_modePreviewKey), findsOneWidget);
      expect(_segmentVariant(tester, _modePreviewKey),
          ShadButtonVariant.secondary);
      expect(
          _segmentVariant(tester, _modeDesignerKey), ShadButtonVariant.ghost);
    });

    testWidgets('the Designer segment is disabled when onBack is null', (
      WidgetTester tester,
    ) async {
      await _pumpPreview(tester); // no onBack
      expect(_segmentDisabled(tester, _modeDesignerKey), isTrue);
    });

    // A preview used on its own can drop the switch, on the wide and the
    // scrolling bar alike.
    for (final Size size in const <Size>[Size(1200, 700), Size(390, 760)]) {
      testWidgets('showModeSwitch: false hides it (${size.width.toInt()}px)', (
        WidgetTester tester,
      ) async {
        await _pumpPreview(tester, size: size, showModeSwitch: false);
        expect(find.byKey(_modeSwitchKey), findsNothing);
        expect(find.byKey(_modeDesignerKey), findsNothing);
        expect(find.byKey(_modePreviewKey), findsNothing);
        expect(find.byKey(_zoomInKey), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('selecting Designer fires onBack once', (
      WidgetTester tester,
    ) async {
      int taps = 0;
      await _pumpPreview(tester, onBack: () => taps++);
      expect(_segmentDisabled(tester, _modeDesignerKey), isFalse);
      await tester.tap(find.byKey(_modeDesignerKey));
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('selecting the already-active Preview segment is a no-op', (
      WidgetTester tester,
    ) async {
      int backs = 0;
      await _pumpPreview(tester, onBack: () => backs++);
      await tester.tap(find.byKey(_modePreviewKey), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(backs, 0);
    });
  });

  group('zoom (shared ZoomControl, absolute scale)', () {
    // The bar shows the scale as a compact "X%" label (the editable field now
    // lives in the popup); read the label off the trigger.
    String level(WidgetTester tester) => tester
        .widget<Text>(find.descendant(
            of: find.byKey(_zoomCaretKey), matching: find.byType(Text)))
        .data!;

    testWidgets(
        'opens fit-to-width; the field shows the computed scale (not a '
        'literal 100%)', (WidgetTester tester) async {
      // A phone-class width (< 600) keeps the fit-to-width default.
      await _pumpPreview(tester, size: const Size(500, 600));
      final double pageW = tester.getSize(find.byKey(_pageKey)).width;
      // Fit-to-width: the page fills the viewport minus the 16px padding/side.
      expect(pageW, moreOrLessEquals(468, epsilon: 1));
      // The label shows that fit as an absolute percentage (200pt page in a
      // 468px-usable viewport ≈ 234%), NOT a literal "100%".
      expect(level(tester), '${(pageW / _page.width * 100).round()}%');
    });

    testWidgets('a desktop-class width opens at 100% by default',
        (WidgetTester tester) async {
      await _pumpPreview(tester, size: const Size(800, 600));
      expect(level(tester), '100%');
      // 100% of the 200pt page = 200px, NOT the fit-to-width ~768px.
      expect(tester.getSize(find.byKey(_pageKey)).width,
          moreOrLessEquals(200, epsilon: 1));
    });

    testWidgets('zoom in enlarges the page (manual ×1.25)',
        (WidgetTester tester) async {
      // A mid-range fit (2.34×) leaves head-room below the 4.0 clamp.
      // The ZoomControl widens the toolbar past 500px so the buttons live in
      // the toolbar's SingleChildScrollView; ensureVisible scrolls them into
      // the hit-test region before tapping.
      await _pumpPreview(tester, size: const Size(500, 600));
      final double before = tester.getSize(find.byKey(_pageKey)).width;
      await tester.ensureVisible(find.byKey(_zoomInKey));
      await tester.tap(find.byKey(_zoomInKey));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(_pageKey)).width, greaterThan(before));
    });

    testWidgets('zoom out shrinks the page below fit (manual ÷1.25)',
        (WidgetTester tester) async {
      await _pumpPreview(tester, size: const Size(500, 600));
      final double fit = tester.getSize(find.byKey(_pageKey)).width;
      await tester.ensureVisible(find.byKey(_zoomOutKey));
      await tester.tap(find.byKey(_zoomOutKey));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(_pageKey)).width, lessThan(fit));
    });

    testWidgets('picking Fit Width from the dropdown re-fits the page',
        (WidgetTester tester) async {
      await _pumpPreview(tester, size: const Size(700, 600));
      // Establish the fit-width baseline explicitly (desktop opens at 100%).
      await _pickFit(tester, _fitWidthKey);
      final double fit = tester.getSize(find.byKey(_pageKey)).width;
      await tester.ensureVisible(find.byKey(_zoomOutKey));
      await tester.tap(find.byKey(_zoomOutKey)); // manual zoom clears the fit
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(_pageKey)).width, lessThan(fit));
      await _pickFit(tester, _fitWidthKey);
      expect(tester.getSize(find.byKey(_pageKey)).width,
          moreOrLessEquals(fit, epsilon: 1));
    });

    testWidgets('picking Fit Page fits the whole page (height-limited)',
        (WidgetTester tester) async {
      // A short, wide viewport: fit-width would overflow the height, so fit-page
      // (height-limited) yields a smaller page than fit-width.
      await _pumpPreview(tester, size: const Size(800, 300));
      // Capture the fit-width width explicitly (desktop opens at 100%).
      await _pickFit(tester, _fitWidthKey);
      final double fitWidthW = tester.getSize(find.byKey(_pageKey)).width;
      await _pickFit(tester, _fitPageKey);
      expect(tester.getSize(find.byKey(_pageKey)).width, lessThan(fitWidthW));
    });

    testWidgets(
        'typing a percentage in the popup field sets the absolute scale',
        (WidgetTester tester) async {
      await _pumpPreview(tester, size: const Size(800, 600));
      // The editable field is in the popup now — open it first.
      await tester.ensureVisible(find.byKey(_zoomCaretKey));
      await tester.tap(find.byKey(_zoomCaretKey));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(_zoomLevelKey), '150');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(level(tester), '150%');
      // 150% of a 200pt page = 300px.
      expect(tester.getSize(find.byKey(_pageKey)).width,
          moreOrLessEquals(300, epsilon: 1));
    });

    testWidgets(
        'zoom clamps at the floor; the button stays enabled (designer '
        'parity)', (WidgetTester tester) async {
      await _pumpPreview(tester, size: const Size(500, 600));
      await tester.ensureVisible(find.byKey(_zoomOutKey));
      for (int i = 0; i < 20; i++) {
        await tester.tap(find.byKey(_zoomOutKey));
        await tester.pumpAndSettle();
      }
      // Never disables (unlike the old preview): it clamps silently.
      expect(tester.widget<ShadIconButton>(find.byKey(_zoomOutKey)).onPressed,
          isNotNull);
      // kMinZoom (0.25) × 200pt = 50px; another tap does not shrink further.
      final double floorW = tester.getSize(find.byKey(_pageKey)).width;
      expect(floorW, moreOrLessEquals(50, epsilon: 0.5));
      await tester.ensureVisible(find.byKey(_zoomOutKey));
      await tester.tap(find.byKey(_zoomOutKey));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(_pageKey)).width,
          moreOrLessEquals(floorW, epsilon: 0.5));
    });

    // E5 round 3 (user-requested parity): on a phone / very narrow bar the
    // preview matches the designer — the Designer|Preview switch goes icon-only.
    // The zoom control is a compact label + popup, so its % label stays.
    testWidgets('phone width: mode switch is icon-only; zoom % label stays',
        (WidgetTester tester) async {
      await _pumpPreview(tester, size: const Size(390, 760), onBack: () {});

      // Mode switch present (by key + glyph) but with no visible text label.
      expect(find.byKey(_modeDesignerKey), findsOneWidget);
      expect(find.byKey(_modePreviewKey), findsOneWidget);
      expect(find.byIcon(LucideIcons.pencilRuler), findsOneWidget);
      expect(find.byIcon(LucideIcons.fileSearch), findsOneWidget);
      expect(find.text('Designer'), findsNothing,
          reason: 'the Designer segment is icon-only on a phone');
      expect(find.text('Preview'), findsNothing,
          reason: 'the Preview segment is icon-only on a phone');

      // Zoom: the compact % label trigger stays on the bar; the editable field
      // is in the (closed) popup, and the +/- buttons remain.
      expect(find.byKey(_zoomCaretKey), findsOneWidget,
          reason: 'the compact zoom % label stays on a phone bar');
      expect(find.byKey(_zoomLevelKey), findsNothing,
          reason: 'the editable field is in the popup, not on the bar');
      expect(find.byKey(_zoomOutKey), findsOneWidget);
      expect(find.byKey(_zoomInKey), findsOneWidget);
    });
  });

  group('export/print toolbar actions', () {
    testWidgets(
        'absent (no buttons, no reserved space, no semantics) when both '
        'callbacks are null — 011 behavior bit-preserved',
        (WidgetTester tester) async {
      await _pumpPreview(tester);
      expect(find.byKey(_exportKey), findsNothing);
      expect(find.byKey(_printKey), findsNothing);
      expect(find.bySemanticsLabel('Export as PDF'), findsNothing);
      expect(find.bySemanticsLabel('Print'), findsNothing);
    });

    testWidgets(
        'a non-null onExportPdf adds the export action; tap invokes the '
        'callback; print stays absent', (WidgetTester tester) async {
      int exports = 0;
      await _pumpPreview(tester, onExportPdf: (RenderedReport _) => exports++);
      expect(find.byKey(_exportKey), findsOneWidget);
      expect(find.byKey(_printKey), findsNothing,
          reason: 'each action appears only with its own callback');
      expect(find.bySemanticsLabel('Export as PDF'), findsOneWidget,
          reason: 'localized accessible name');
      // Page-nav leads the toolbar, so on this narrow surface the bar scrolls
      // horizontally — surface the action before tapping.
      await tester.ensureVisible(find.byKey(_exportKey));
      await tester.tap(find.byKey(_exportKey));
      await tester.pumpAndSettle();
      expect(exports, 1,
          reason: 'the library invokes the callback and performs no I/O');
    });

    testWidgets('a non-null onPrint adds the print action; tap invokes it',
        (WidgetTester tester) async {
      int prints = 0;
      await _pumpPreview(tester, onPrint: (RenderedReport _) => prints++);
      expect(find.byKey(_printKey), findsOneWidget);
      expect(find.byKey(_exportKey), findsNothing);
      expect(find.bySemanticsLabel('Print'), findsOneWidget);
      await tester.ensureVisible(find.byKey(_printKey));
      await tester.tap(find.byKey(_printKey));
      await tester.pumpAndSettle();
      expect(prints, 1);
    });

    testWidgets('both callbacks wired -> both actions, independently invoked',
        (WidgetTester tester) async {
      int exports = 0;
      int prints = 0;
      await _pumpPreview(tester,
          onExportPdf: (RenderedReport _) => exports++,
          onPrint: (RenderedReport _) => prints++);
      await tester.ensureVisible(find.byKey(_exportKey));
      await tester.tap(find.byKey(_exportKey));
      await tester.ensureVisible(find.byKey(_printKey));
      await tester.tap(find.byKey(_printKey));
      await tester.pumpAndSettle();
      expect(exports, 1);
      expect(prints, 1);
    });

    testWidgets('keyboard activation invokes the callbacks',
        (WidgetTester tester) async {
      int exports = 0;
      int prints = 0;
      await _pumpPreview(tester,
          onExportPdf: (RenderedReport _) => exports++,
          onPrint: (RenderedReport _) => prints++);
      await _activateWithKeyboard(tester, _exportKey, LogicalKeyboardKey.enter);
      expect(exports, 1, reason: 'Enter activates the focused export action');
      await _activateWithKeyboard(tester, _printKey, LogicalKeyboardKey.enter);
      expect(prints, 1, reason: 'Enter activates the focused print action');
    });
  });

  // #101: the actions receive the report they act on, may be async, disable
  // their own button while the returned future runs, and route a failure to
  // onError — the designer's convention for host callbacks.
  group('preview — async export / print', () {
    testWidgets('the callback receives the report the preview shows',
        (WidgetTester tester) async {
      final RenderedReport shown = _report();
      RenderedReport? exported;
      RenderedReport? printed;
      await _pumpPreview(tester,
          report: shown,
          onExportPdf: (RenderedReport r) => exported = r,
          onPrint: (RenderedReport r) => printed = r);
      await tester.ensureVisible(find.byKey(_exportKey));
      await tester.tap(find.byKey(_exportKey));
      await tester.ensureVisible(find.byKey(_printKey));
      await tester.tap(find.byKey(_printKey));
      await tester.pumpAndSettle();
      expect(exported, same(shown));
      expect(printed, same(shown));
    });

    testWidgets('an action is disabled while its future runs',
        (WidgetTester tester) async {
      int exports = 0;
      int prints = 0;
      Completer<void> pending = Completer<void>();
      await _pumpPreview(tester,
          onExportPdf: (RenderedReport _) {
            exports++;
            return pending.future;
          },
          onPrint: (RenderedReport _) => prints++);
      await tester.ensureVisible(find.byKey(_exportKey));
      await tester.tap(find.byKey(_exportKey));
      await tester.pump();
      expect(exports, 1);

      await tester.tap(find.byKey(_exportKey));
      await tester.pump();
      expect(exports, 1, reason: 'a second tap must not start a second export');
      await tester.ensureVisible(find.byKey(_printKey));
      await tester.tap(find.byKey(_printKey));
      await tester.pump();
      expect(prints, 1, reason: 'only the running action is disabled');

      pending.complete();
      await tester.pumpAndSettle();
      pending = Completer<void>()..complete();
      await tester.ensureVisible(find.byKey(_exportKey));
      await tester.tap(find.byKey(_exportKey));
      await tester.pumpAndSettle();
      expect(exports, 2, reason: 're-enabled once the future completes');
    });

    testWidgets('two activations in one frame start one action',
        (WidgetTester tester) async {
      int exports = 0;
      final Completer<void> pending = Completer<void>();
      await _pumpPreview(tester, onExportPdf: (RenderedReport _) {
        exports++;
        return pending.future;
      });
      await tester.ensureVisible(find.byKey(_exportKey));
      // No pump between the taps: the button has not rebuilt disabled yet, so
      // only the action's own busy check can stop the second one.
      await tester.tap(find.byKey(_exportKey));
      await tester.tap(find.byKey(_exportKey));
      await tester.pump();
      expect(exports, 1);
      pending.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('a rejected future goes to onError and re-enables the action',
        (WidgetTester tester) async {
      final List<Object> errors = <Object>[];
      int exports = 0;
      await _pumpPreview(tester,
          onExportPdf: (RenderedReport _) async {
            exports++;
            throw StateError('disk full');
          },
          onError: (Object e, StackTrace _) => errors.add(e));
      await tester.ensureVisible(find.byKey(_exportKey));
      await tester.tap(find.byKey(_exportKey));
      await tester.pumpAndSettle();
      expect(errors.single, isStateError);

      await tester.tap(find.byKey(_exportKey));
      await tester.pumpAndSettle();
      expect(exports, 2);
    });

    testWidgets('a synchronous throw goes to onError',
        (WidgetTester tester) async {
      final List<Object> errors = <Object>[];
      await _pumpPreview(tester,
          onPrint: (RenderedReport _) => throw StateError('no printer'),
          onError: (Object e, StackTrace _) => errors.add(e));
      await tester.ensureVisible(find.byKey(_printKey));
      await tester.tap(find.byKey(_printKey));
      await tester.pumpAndSettle();
      expect(errors.single, isStateError);
    });
  });

  // the preview's right slot carries the viewing
  // actions exclusively — none of the designer's editing-only actions appear.
  group('preview — mode-specific actions', () {
    testWidgets('the right slot shows the viewing actions', (
      WidgetTester tester,
    ) async {
      await _pumpPreview(tester,
          onExportPdf: (RenderedReport _) {}, onPrint: (RenderedReport _) {});
      expect(find.byKey(_exportKey), findsOneWidget);
      expect(find.byKey(_printKey), findsOneWidget);
      expect(find.byKey(_zoomInKey), findsOneWidget);
      expect(find.byKey(_zoomOutKey), findsOneWidget);
      expect(find.byKey(_prevKey), findsOneWidget);
      expect(find.byKey(_nextKey), findsOneWidget);
    });

    testWidgets('no designer-only signature action is present', (
      WidgetTester tester,
    ) async {
      await _pumpPreview(tester,
          onExportPdf: (RenderedReport _) {}, onPrint: (RenderedReport _) {});
      // Undo/redo and the editing groups are designer-only.
      expect(
          find.byKey(const ValueKey<String>('jet_print.designer.action.undo')),
          findsNothing);
      expect(
          find.byKey(const ValueKey<String>('jet_print.designer.action.redo')),
          findsNothing);
      expect(
          find.byKey(const ValueKey<String>('jet_print.designer.action.cut')),
          findsNothing);
    });
  });
}
