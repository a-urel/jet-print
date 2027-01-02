/// Write-side builder for a [PageFrame]: renderers append primitives,
/// then [build] snapshots them into an immutable frame.
library;

import '../../domain/page_format.dart';
import 'page_frame.dart';
import 'primitive.dart';

/// Accumulates [FramePrimitive]s for one [page].
class FrameBuilder {
  /// Creates a builder for [page].
  FrameBuilder(this.page);

  /// The page being built.
  final PageFormat page;

  final List<FramePrimitive> _primitives = <FramePrimitive>[];

  final List<int> _designOnly = <int>[];

  /// Whether what is added now belongs on the exported page. The layouter sets
  /// it per element, so no renderer has to know about it.
  bool printable = true;

  /// Appends [primitive] in paint order.
  void add(FramePrimitive primitive) {
    if (!printable) _designOnly.add(_primitives.length);
    _primitives.add(primitive);
  }

  /// Snapshots the accumulated primitives into an immutable [PageFrame].
  PageFrame build() =>
      PageFrame(page: page, primitives: _primitives, designOnly: _designOnly);
}
