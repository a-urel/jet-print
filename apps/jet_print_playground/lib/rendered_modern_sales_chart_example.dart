/// Renders the modern sales-chart sample over the same rows as the classic one
/// ([kSampleSalesMonths]), through `package:jet_print/jet_print.dart` only.
library;

import 'package:flutter/widgets.dart' show Locale;
import 'package:jet_print/jet_print.dart';

import 'modern_sales_chart_sample.dart';
import 'rendered_sales_chart_example.dart';
import 'sales_chart_sample.dart';

/// Renders [modernSalesChartDefinition] over [salesChartDataSource].
///
/// [definition] lets the designer tab preview its live edits, and [source] and
/// [locale] let a caller bring other rows or another language: a modern chart
/// writes its numbers with the locale's decimal separator.
RenderedReport renderModernSalesChartDefinition({
  ReportDefinition? definition,
  JetDataSource? source,
  Locale locale = const Locale('en'),
  List<JetFontFamily> fonts = const <JetFontFamily>[],
}) =>
    JetReportEngine().renderDefinition(
      definition ?? modernSalesChartDefinition(),
      source ?? salesChartDataSource(),
      options: RenderOptions(
        locale: locale,
        knownFields: _schemaFieldNames(salesChartSchema.fields),
        fonts: fonts,
      ),
    );

/// Every field name the schema declares, top-level and nested.
Set<String> _schemaFieldNames(List<FieldDef> fields) => <String>{
      for (final FieldDef f in fields) ...<String>{
        f.name,
        ..._schemaFieldNames(f.fields),
      },
    };
