/// A painted page's display list: a flat, immutable list of
/// positioned primitives plus the page geometry. The WYSIWYG hand-off to paint.
library;

import '../../domain/page_format.dart';
import '../../domain/value_equality.dart';
import 'primitive.dart';

/// An immutable page frame: [primitives] positioned on [page].
class PageFrame with ValueEquality {
  /// Creates a page frame; [primitives] and [designOnly] are copied into
  /// unmodifiable lists.
  PageFrame({
    required this.page,
    required List<FramePrimitive> primitives,
    List<int> designOnly = const <int>[],
  })  : primitives = List<FramePrimitive>.unmodifiable(primitives),
        designOnly = List<int>.unmodifiable(designOnly);

  /// The physical page.
  final PageFormat page;

  /// The positioned primitives, in paint order.
  final List<FramePrimitive> primitives;

  /// The indices in [primitives], ascending, drawn by elements that are not
  /// `printable`. Empty for nearly every page.
  final List<int> designOnly;

  /// This frame as it is exported: without the [designOnly] primitives.
  ///
  /// The designer and the preview paint the frame itself; the exporter paints
  /// this one, through the same painters. It is the same instance when there is
  /// nothing to leave out.
  PageFrame get printed {
    if (designOnly.isEmpty) return this;
    final Set<int> dropped = designOnly.toSet();
    return PageFrame(page: page, primitives: <FramePrimitive>[
      for (int i = 0; i < primitives.length; i++)
        if (!dropped.contains(i)) primitives[i],
    ]);
  }

  @override
  List<Object?> get props => <Object?>[page, primitives, designOnly];

  @override
  String toString() => 'PageFrame(${primitives.length} primitives)';
}
