/// JSON codec for [ChartElement]. Serialize-by-name, omit-when-default; the
/// fill-time [ChartElement.points] are never persisted.
library;

import '../bool_property.dart';
import '../elements/chart_element.dart';
import '../geometry.dart';
import '../styles/color.dart';
import 'element_codec.dart';
import 'report_format_exception.dart';

/// Serializes [ChartElement] to/from its field map.
class ChartElementCodec extends ElementCodec<ChartElement> {
  /// Const constructor (stateless).
  const ChartElementCodec();

  @override
  ChartElement fromJson(Map<String, Object?> json) {
    // Tolerant parse: an unrecognized chartType (e.g. one a newer version added)
    // loads as ChartType.bar — a safe render default — and the original name
    // is preserved in `unknownChartType`, so re-saving does not lose it.
    final String rawType = json['chartType'] as String? ?? 'bar';
    final ChartType? known = ChartType.values.asNameMap()[rawType];
    final ChartType type = known ?? ChartType.bar;
    return ChartElement(
      id: json['id']! as String,
      bounds:
          JetRect.fromJson((json['bounds']! as Map).cast<String, Object?>()),
      chartType: type,
      unknownChartType: known == null ? rawType : null,
      collectionField: json['collectionField'] as String? ?? '',
      valueExpression: json['valueExpression'] as String? ?? '',
      categoryExpression: json['categoryExpression'] as String?,
      title: json['title'] as String?,
      showAxes: (json['showAxes'] as bool?) ?? true,
      showValueLabels: (json['showValueLabels'] as bool?) ?? false,
      showLegend: (json['showLegend'] as bool?) ?? false,
      seriesColor: json['seriesColor'] is String
          ? JetColor.fromJson(json['seriesColor']! as String)
          : kDefaultChartColor,
      look: _parseLook(json['look']),
      name: json['name'] as String?,
      visible: json['visible'] is Map
          ? BoolProperty.fromJson(
              (json['visible']! as Map).cast<String, Object?>())
          : const BoolProperty(),
    );
  }

  @override
  Map<String, Object?> toJson(ChartElement el) => <String, Object?>{
        'id': el.id,
        'bounds': el.bounds.toJson(),
        'chartType': el.unknownChartType ?? el.chartType.name,
        'collectionField': el.collectionField,
        'valueExpression': el.valueExpression,
        if (el.categoryExpression != null)
          'categoryExpression': el.categoryExpression,
        if (el.title != null) 'title': el.title,
        if (!el.showAxes) 'showAxes': false,
        if (el.showValueLabels) 'showValueLabels': true,
        if (el.showLegend) 'showLegend': true,
        if (el.seriesColor != kDefaultChartColor)
          'seriesColor': el.seriesColor.toJson(),
        if (el.look != ChartLook.classic) 'look': el.look.name,
        if (el.name != null) 'name': el.name,
        if (el.visible != const BoolProperty()) 'visible': el.visible.toJson(),
      };

  /// Absent means classic. An unknown look is refused, not preserved as an
  /// unknown `chartType` is: a build that adds a look stamps the reports that
  /// use it with a newer schema version, so one never reaches this codec.
  static ChartLook _parseLook(Object? raw) {
    if (raw == null) return ChartLook.classic;
    final ChartLook? look = ChartLook.values.asNameMap()[raw];
    if (look == null) {
      throw ReportFormatException('Unknown chart look "$raw".');
    }
    return look;
  }
}
