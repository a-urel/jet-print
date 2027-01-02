/// Wires all built-in expression function families.
library;

import '../function_registry.dart';
import 'format_functions.dart';
import 'logic_functions.dart';
import 'math_functions.dart';
import 'page_functions.dart';
import 'string_functions.dart';

/// Registers every built-in function family (math, string, logic, format,
/// page) into [registry]. Further functions can be registered afterwards, and families can
/// be registered individually via the per-family entry points, from inside the
/// package only. A host's own functions are added on top by
/// `registerHostFunctions` (`expression/host_functions.dart`).
void registerBuiltInFunctions(JetFunctionRegistry registry) {
  registerMathFunctions(registry);
  registerStringFunctions(registry);
  registerLogicFunctions(registry);
  registerFormatFunctions(registry);
  registerPageFunctions(registry);
}
