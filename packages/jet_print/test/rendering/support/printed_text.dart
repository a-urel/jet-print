/// Reads back what a rendered page prints, from its display list.
library;

import 'package:jet_print/src/rendering/engine/rendered_report.dart';
import 'package:jet_print/src/rendering/frame/primitive.dart';
import 'package:jet_print/src/rendering/text/text_measurer.dart';

/// The non-empty texts on page [index] of [report], lines joined by a space.
Set<String> printedTextOf(RenderedReport report, int index) => <String>{
      for (final TextRunPrimitive p
          in frameOf(report.pageAt(index)).primitives.whereType())
        p.lines.map((TextLine l) => l.text).join(' ').trim(),
    }..remove('');
