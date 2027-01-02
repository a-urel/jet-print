/// Resolves a single authored element into its resolved copy,
/// honoring the 007a §3 field-partition contract: same concrete type, same
/// id/bounds/style; only the data-bearing field changes. Text `expression`s are
/// evaluated; image `FieldImageSource`s become `BytesImageSource`; every other
/// type (shape, barcode, custom) passes through unchanged.
library;

import 'dart:convert';
import 'dart:typed_data';

import '../../data/collection_rows.dart';
import '../../data/data_row.dart';
import '../../data/field_def.dart';
import '../../domain/bool_property.dart';
import '../../domain/elements/barcode_element.dart';
import '../../domain/elements/chart_element.dart';
import '../../domain/elements/image_element.dart';
import '../../domain/elements/image_source.dart';
import '../../domain/elements/text_element.dart';
import '../../domain/report_element.dart';
import '../../expression/expression.dart';
import '../../expression/expression_exception.dart';
import '../../expression/format/apply_jet_format.dart';
import '../../expression/function_registry.dart';
import '../../expression/value.dart';
import 'diagnostic_budget.dart';
import 'fill_eval_context.dart';
import 'report_diagnostics.dart';
import 'visibility.dart';

/// Resolves elements against a row + variables, recording diagnostics.
class ElementResolver {
  /// Creates a resolver sharing [diagnostics] and the [warnedFields] dedup set.
  ///
  /// In a **schema-aware** context the caller supplies [knownFields] (the names
  /// declared by the active data source). A text binding that references a field
  /// outside that set resolves to [unresolvedFieldToken]. When
  /// [knownFields] is null (a headless render with no declared schema) behavior
  /// is unchanged — a missing field resolves empty — so existing reports never
  /// regress.
  ElementResolver({
    required this.functions,
    required this.diagnostics,
    Set<String>? warnedFields,
    this.knownFields,
    this.unresolvedFieldToken = '#ERROR',
    this.budget,
  }) : warnedFields = warnedFields ?? <String>{};

  /// The function registry for expression evaluation.
  final JetFunctionRegistry functions;

  /// The shared diagnostics sink.
  final ReportDiagnostics diagnostics;

  /// Shared missing-field dedup set.
  final Set<String> warnedFields;

  /// The field names declared by the active data source, or null when the
  /// render is not schema-aware (see the constructor).
  final Set<String>? knownFields;

  /// The text rendered for a binding to a field absent from [knownFields].
  /// Defaults to the literal `#ERROR`; the designer/preview pass a localized
  /// value so the render layer never imports l10n.
  final String unresolvedFieldToken;

  /// The per-row diagnostic budget (spec E2), or null when the caller does not
  /// supply one (warnings then fall back to global dedup).
  final DiagnosticBudget? budget;

  /// Image elements already diagnosed for a URL-only source, so a band that
  /// repeats per row warns once per element, not once per instance.
  final Set<String> _warnedUrlImages = <String>{};

  /// Whether [element] is visible for this row (FR — visible property). Builds
  /// the same evaluation context a text expression sees; fail-safe to visible.
  bool isVisible(
    ReportElement element, {
    DataRow? row,
    Map<String, Object?> params = const <String, Object?>{},
    Map<String, JetValue> variables = const <String, JetValue>{},
  }) {
    if (element.visible == const BoolProperty()) return true; // fast path
    final Set<String> pageRefs = <String>{};
    final FillEvalContext ctx = FillEvalContext(
      row: row,
      params: params,
      variables: variables,
      functions: functions,
      diagnostics: diagnostics,
      warnedFields: warnedFields,
      pageRefs: pageRefs,
      elementId: element.id,
      budget: budget,
    );
    return resolveVisibility(element.visible, ctx, diagnostics,
        id: element.id, pageRefs: pageRefs);
  }

  /// Returns the resolved copy of [element].
  ReportElement resolve(
    ReportElement element, {
    DataRow? row,
    Map<String, Object?> params = const <String, Object?>{},
    Map<String, JetValue> variables = const <String, JetValue>{},
  }) {
    if (element is ChartElement) {
      return _resolveChart(element,
          row: row, params: params, variables: variables);
    }
    if (element is BarcodeElement) {
      return _resolveBarcode(element, row);
    }
    if (element is TextElement && element.expression != null) {
      return _resolveText(element,
          row: row, params: params, variables: variables);
    }
    if (element is ImageElement && element.source is FieldImageSource) {
      return _resolveImage(element, row);
    }
    if (element is ImageElement && element.source is UrlImageSource) {
      // The library performs no I/O — a URL-only source
      // cannot resolve to bytes here, so the shared renderer draws a
      // placeholder and the host is told why.
      if (_warnedUrlImages.add(element.id)) {
        diagnostics.warning(
            'Image "${element.id}" has a URL-only source; the library '
            'performs no network I/O (supply bytes via the data source or '
            'embed them) — a placeholder renders',
            elementId: element.id);
      }
      return element;
    }
    return element;
  }

  ChartElement _resolveChart(
    ChartElement el, {
    required DataRow? row,
    required Map<String, Object?> params,
    required Map<String, JetValue> variables,
  }) {
    final Object? raw = (row != null && row.hasField(el.collectionField))
        ? row.field(el.collectionField)
        : null;
    final List<DataRow> rows =
        coerceCollectionRows(raw, declaredChildFields: const <FieldDef>[]);

    final Expression valueExpr;
    final Expression? catExpr;
    try {
      valueExpr = Expression.parse(el.valueExpression);
      catExpr = el.categoryExpression == null
          ? null
          : Expression.parse(el.categoryExpression!);
    } on ExpressionException catch (e) {
      diagnostics.error('Expression parse failed: ${e.message}',
          elementId: el.id);
      return el.copyWith(points: const <ChartPoint>[]);
    }

    final List<ChartPoint> pts = <ChartPoint>[];
    for (var i = 0; i < rows.length; i++) {
      final FillEvalContext ctx = FillEvalContext(
        row: rows[i],
        params: params,
        variables: variables,
        functions: functions,
        diagnostics: diagnostics,
        warnedFields: warnedFields,
        pageRefs: <String>{},
        elementId: el.id,
        budget: budget,
      );
      final JetValue v = valueExpr.evaluate(ctx);
      final double value;
      if (v is JetNumber && v.value.isFinite) {
        value = v.value.toDouble();
      } else if (v is JetNumber) {
        // An infinite (or NaN) value has no place on a value axis: plotting it
        // would throw when the axis is scaled. Drop it to 0, like a non-number.
        value = 0;
        if (warnedFields.add('chart-inf:${el.id}')) {
          diagnostics.warning(
              'Chart "${el.id}" value expression resolved to a non-finite '
              'number; plotted as 0',
              elementId: el.id);
        }
      } else {
        value = 0;
        if (warnedFields.add('chart-nan:${el.id}')) {
          diagnostics.warning(
              'Chart "${el.id}" value expression did not resolve to a number',
              elementId: el.id);
        }
      }
      final String label =
          catExpr == null ? '${i + 1}' : jetStringify(catExpr.evaluate(ctx));
      pts.add(ChartPoint(label, value));
    }
    return el.copyWith(points: pts);
  }

  TextElement _resolveText(
    TextElement el, {
    required DataRow? row,
    required Map<String, Object?> params,
    required Map<String, JetValue> variables,
  }) {
    final Set<String> pageRefs = <String>{};
    final FillEvalContext ctx = FillEvalContext(
      row: row,
      params: params,
      variables: variables,
      functions: functions,
      diagnostics: diagnostics,
      warnedFields: warnedFields,
      pageRefs: pageRefs,
      elementId: el.id,
      budget: budget,
    );
    final Expression parsed;
    try {
      parsed = Expression.parse(el.expression!);
    } on ExpressionException catch (e) {
      diagnostics.error('Expression parse failed: ${e.message}',
          elementId: el.id);
      return TextElement(
          id: el.id,
          bounds: el.bounds,
          text: '!ERR',
          style: el.style,
          printable: el.printable);
    }
    // Schema-aware unresolved-binding check: a reference to a
    // field the data source does not declare renders the (localizable) token.
    final Set<String>? known = knownFields;
    if (known != null) {
      final List<String> missing = <String>[
        for (final String f in parsed.references.fields)
          if (!known.contains(f)) f,
      ];
      if (missing.isNotEmpty) {
        if (warnedFields.add(missing.first)) {
          diagnostics.warning(
              'Field(s) ${missing.join(', ')} are not in the data source',
              elementId: el.id);
        }
        return TextElement(
            id: el.id,
            bounds: el.bounds,
            text: unresolvedFieldToken,
            style: el.style,
            printable: el.printable);
      }
    }
    final JetValue value = parsed.evaluate(ctx);
    if (pageRefs.isNotEmpty) {
      diagnostics.error(
        'Page-scoped variable(s) ${pageRefs.join(', ')} are only allowed in '
        'page/column header/footer text elements',
        elementId: el.id,
      );
      // Preserve the authored text; clear the (illegal) expression.
      return TextElement(
          id: el.id,
          bounds: el.bounds,
          text: el.text,
          style: el.style,
          printable: el.printable);
    }
    // Once per element and message for the whole fill: the same error on every
    // row (a `1 / 0`, an unparseable variable it prints) is one problem, and a
    // per-row repeat would bypass the row budget — 10k rows, 10k diagnostics.
    if (value is JetError &&
        warnedFields.add('expr-error:${el.id}:${value.message}')) {
      diagnostics.error('Expression error: ${value.message}', elementId: el.id);
    }
    // Apply the label's display format: a non-empty pattern that
    // does not fit the value's type, or is malformed, leaves the value unchanged
    // — never an error token.
    final String? format = el.format;
    final JetValue formatted = (format != null && format.isNotEmpty)
        ? applyJetFormat(value, format)
        : value;
    return TextElement(
        id: el.id,
        bounds: el.bounds,
        text: jetStringify(formatted),
        style: el.style,
        printable: el.printable);
  }

  ImageElement _resolveImage(ImageElement el, DataRow? row) {
    final String field = (el.source as FieldImageSource).field;
    if (row != null && row.hasField(field)) {
      final Object? value = row.field(field);
      // Defensively copy every byte form so the resolved element is an
      // independent snapshot, never aliasing the data source's buffer.
      if (value is Uint8List) {
        return _withBytes(el, Uint8List.fromList(value));
      }
      if (value is List<int>) {
        return _withBytes(el, Uint8List.fromList(value));
      }
      if (value is String) {
        try {
          return _withBytes(el, base64Decode(value));
        } on FormatException {
          diagnostics.warning(
              'Image field "$field" contains an invalid base64 string',
              elementId: el.id);
          return el;
        }
      }
    }
    diagnostics.warning('Image field "$field" did not resolve to bytes',
        elementId: el.id);
    return el;
  }

  ImageElement _withBytes(ImageElement el, Uint8List bytes) => ImageElement(
      id: el.id,
      bounds: el.bounds,
      source: BytesImageSource(bytes),
      fit: el.fit,
      name: el.name,
      visible: el.visible,
      printable: el.printable);

  BarcodeElement _resolveBarcode(BarcodeElement el, DataRow? row) {
    String value = el.data;
    final String? field = el.dataField;
    if (field != null) {
      final Set<String>? known = knownFields;
      if (known != null && !known.contains(field)) {
        if (warnedFields.add(field)) {
          diagnostics.warning('Field "$field" is not in the data source',
              elementId: el.id);
        }
        value = '';
      } else if (row != null && row.hasField(field)) {
        final Object? v = row.field(field);
        // The digits that a text prints: `96385074.0` is no EAN.
        value =
            v is double ? jetStringify(JetValue.from(v)) : v?.toString() ?? '';
      } else {
        value = '';
      }
    }

    // Flatten the binding so the renderer sees a literal.
    return field == null ? el : el.copyWith(data: value, dataField: () => null);
  }
}
