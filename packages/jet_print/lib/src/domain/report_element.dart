/// The base type for everything placed on a band.
library;

import 'bool_property.dart';
import 'geometry.dart';

/// An immutable element definition positioned at absolute [bounds] within its
/// band. Concrete subtypes (text, image, line, barcode, …) add their own fields
/// and a stable [typeKey] used for serialization dispatch.
abstract class ReportElement {
  /// Creates an element with a unique [id] and absolute [bounds], and an
  /// optional human-facing [name].
  const ReportElement(
      {required this.id,
      required this.bounds,
      this.name,
      this.visible = const BoolProperty(),
      this.printable = true});

  /// Stable, unique identifier within a template (used for selection/binding).
  final String id;

  /// Absolute position and size within the owning band, in points.
  final JetRect bounds;

  /// Optional human-facing display name. When null/blank the UI shows a
  /// fallback (the element's text, or its type label). Never referenced by
  /// expressions; purely a label. Unconstrained — may be empty or duplicated.
  final String? name;

  /// Whether this element renders. A static bool or a boolean expression
  /// (BoolProperty); when invisible the element is omitted at fill time and
  /// never painted. Defaults to always-visible.
  final BoolProperty visible;

  /// Whether this element is part of the exported page. Defaults to true.
  ///
  /// With false it is design-only: the designer and the preview draw it, and
  /// the PDF, the PNG and the print job leave it out. Use it for the scan of a
  /// pre-printed form, which the paper already carries. It takes part in layout
  /// like any other element, so pages break in the same places either way.
  final bool printable;

  /// Stable string key identifying this element's type for serialization.
  /// Must be unique per registered type (see `ElementCodecRegistry`).
  String get typeKey;

  /// The base-class fields every concrete element's equality must include.
  /// Value-equal subclasses spread this first in their `ValueEquality.props`
  /// (`props => [...baseProps, own, fields]`), so a field added here flows
  /// into every subclass's equality without touching each one.
  List<Object?> get baseProps =>
      <Object?>[id, bounds, name, visible, printable];

  /// Returns a copy of this element of the **same concrete type** repositioned
  /// (and/or resized) to [bounds], with every other field preserved.
  ///
  /// This is the polymorphic move/resize primitive the designer edits through:
  /// editing one element never disturbs another. An
  /// [UnknownElement] is intentionally a no-op passthrough — its preserved JSON
  /// is never rewritten.
  ReportElement withBounds(JetRect bounds);

  /// Returns a copy of this element of the **same concrete type** with its
  /// display [name] replaced (pass `null` to clear), every other field
  /// preserved. The polymorphic rename primitive (mirrors [withBounds]). An
  /// [UnknownElement] is a no-op passthrough (its preserved JSON is inert).
  ReportElement withName(String? name);

  /// Returns a copy of this element of the **same concrete type** with its
  /// [visible] property replaced, every other field preserved. The polymorphic
  /// visibility primitive (mirrors [withName]). An [UnknownElement] is a no-op
  /// passthrough (its preserved JSON is inert).
  ReportElement withVisible(BoolProperty visible);

  /// Returns a copy of this element of the **same concrete type** with
  /// [printable] replaced, every other field preserved (mirrors [withVisible]).
  ///
  /// Every element type of this library does so, except [UnknownElement], which
  /// is a no-op passthrough. This base returns the element unchanged, so that a
  /// subclass written before [printable] existed still compiles.
  ReportElement withPrintable(bool printable) => this;
}
