/// Provides the host's expression functions to the designer subtree (#135).
library;

import 'package:flutter/widgets.dart';

import '../expression/host_functions.dart';

/// An [InheritedWidget] sharing `JetReportDesigner.functions` with the
/// expression editor, which offers them and accepts calls to them.
class DesignerFunctionScope extends InheritedWidget {
  /// Shares [functions] with [child].
  const DesignerFunctionScope({
    required this.functions,
    required super.child,
    super.key,
  });

  /// The host's functions, already checked by `checkHostFunctions`.
  final List<JetFunction> functions;

  /// The functions above [context], or none when no scope is present (a panel
  /// pumped in isolation).
  ///
  /// A plain read, not a dependency: the one reader opens the expression editor
  /// from a tap, and the editor keeps the list it was opened with.
  static List<JetFunction> read(BuildContext context) =>
      context
          .getInheritedWidgetOfExactType<DesignerFunctionScope>()
          ?.functions ??
      const <JetFunction>[];

  @override
  bool updateShouldNotify(DesignerFunctionScope oldWidget) =>
      !identical(oldWidget.functions, functions);
}
