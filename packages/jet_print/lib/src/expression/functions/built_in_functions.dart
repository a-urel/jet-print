/// Wires all built-in expression function families.
library;

import '../function_registry.dart';
import 'date_functions.dart';
import 'format_functions.dart';
import 'logic_functions.dart';
import 'math_functions.dart';
import 'number_words_functions.dart';
import 'page_functions.dart';
import 'string_functions.dart';

/// Registers every built-in function family (math, string, logic, format,
/// number words, date, page) into [registry]. Further functions can be registered afterwards, and families can
/// be registered individually via the per-family entry points, from inside the
/// package only. A host's own functions are added on top by
/// `registerHostFunctions` (`expression/host_functions.dart`).
void registerBuiltInFunctions(JetFunctionRegistry registry) {
  registerMathFunctions(registry);
  registerStringFunctions(registry);
  registerLogicFunctions(registry);
  registerFormatFunctions(registry);
  registerNumberWordsFunctions(registry);
  registerDateFunctions(registry);
  registerPageFunctions(registry);
}
