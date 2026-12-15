/// The environment passed to an [ElementRenderer]'s measure/emit.
///
/// It carries the [TextMeasurer] and, for a report render, a sink for warnings
/// a renderer finds while it draws. It deliberately exposes neither
/// resolved values (renderers render the element they are handed — the
/// resolved-element seam) nor a separate `FontRegistry` (the measurer is the
/// single font authority via `MeasuredText.fontFamily`).
library;

import '../text/text_measurer.dart';

/// Carries the shared text-measurement environment for a render pass.
class RenderContext {
  /// Creates a context over [measurer].
  const RenderContext({required this.measurer, this.warn});

  /// Lays out text into lines (and reports the resolved font family).
  final TextMeasurer measurer;

  /// Records a warning found while drawing the element with `elementId`, or null
  /// when nobody collects them (the design canvas). A page may be built more
  /// than once, so the receiver drops repeats.
  final void Function(String message, {String? elementId})? warn;
}
