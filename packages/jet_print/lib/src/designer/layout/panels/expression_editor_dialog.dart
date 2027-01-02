/// The fx expression editor (032): a right-side sheet that composes a value-field
/// expression in the friendly template syntax, with field + function palettes
/// and live syntax/resolution feedback. Presentation only — it speaks the same
/// language as the inline field (`value_template_compiler`) and returns the
/// edited text for the caller to commit through its existing onCommit path.
library;

import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../../data/binding_scope.dart';
import '../../../data/field_def.dart';
import '../../../expression/expression.dart';
import '../../../expression/host_functions.dart';
import '../../designer_function_scope.dart';
import '../../l10n/expression_function_description.dart';
import '../../l10n/jet_print_localizations.dart';
import '../../template/expression_function_catalog.dart';
import '../../template/value_template_compiler.dart';

const String _k = 'jet_print.designer.exprEditor';

/// Opens the expression editor seeded with [initialText]; returns the committed
/// text on Insert, or null on Cancel/dismiss. [resolvableNames] is the band's
/// resolvable name set; [fields] is the in-scope field palette.
/// [descendantOperands] is the set of descendant leaf names valid as aggregate
/// operands; [descendantFields] is the palette of marked deeper
/// field buttons. The host's functions are read from the [DesignerFunctionScope]
/// above [context], which the sheet's own route no longer sees.
Future<String?> showExpressionEditor(
  BuildContext context, {
  required String initialText,
  required Set<String> resolvableNames,
  required List<FieldDef> fields,
  Set<String> descendantOperands = const <String>{},
  List<FieldDef> descendantFields = const <FieldDef>[],
}) {
  final List<JetFunction> functions = DesignerFunctionScope.read(context);
  return showShadSheet<String>(
    context: context,
    side: ShadSheetSide.right,
    builder: (BuildContext context) => _ExpressionEditorDialog(
      initialText: initialText,
      resolvableNames: resolvableNames,
      fields: fields,
      descendantOperands: descendantOperands,
      descendantFields: descendantFields,
      functions: functions,
    ),
  );
}

/// The live verdict for the edited text.
sealed class EditorStatus {
  const EditorStatus();
}

/// The text is a well-formed binding with all refs in scope, or a plain literal.
class StatusValid extends EditorStatus {
  const StatusValid();
}

/// The text looks like a `{…}` binding but does not parse.
class StatusSyntaxError extends EditorStatus {
  const StatusSyntaxError();
}

/// The text is a well-formed binding but references the out-of-scope [name].
class StatusUnresolved extends EditorStatus {
  const StatusUnresolved(this.name);

  /// The first referenced field that is not in the resolvable name set.
  final String name;
}

/// The text is a well-formed binding whose fields are in scope, but it calls
/// [name], which is neither built in nor one of the host's functions.
class StatusUnknownFunction extends EditorStatus {
  const StatusUnknownFunction(this.name);

  /// The first called name nothing answers.
  final String name;
}

/// Pure status computation, unit-testable independent of the widget.
/// - A binding (`{…}` / `[field]`): every `$F{}` ref must resolve — it is
///   resolvable when it is in [names], or when it is an aggregate operand and a
///   [descendantOperands] leaf. A bare descendant ref (not an
///   aggregate operand) stays unresolved. First out-of-scope ref →
///   unresolved(that name).
/// - A binding whose fields resolve but which calls a name that is neither built
///   in nor in [functions] → unknown function(that name).
/// - A `{…}`-wrapped value that does NOT parse to a binding → syntax error.
/// - Plain literal text → valid.
EditorStatus statusFor(String text, Set<String> names,
    {Set<String> descendantOperands = const <String>{},
    List<JetFunction> functions = const <JetFunction>[]}) {
  final ValueParse parse = parseValueField(text);
  if (parse is BindingValue) {
    Set<String> operandRefs;
    Set<String> calls;
    try {
      final Expression parsed = Expression.parse(parse.expression);
      operandRefs = parsed.aggregateOperandFields;
      calls = parsed.calledFunctions;
    } on Object {
      operandRefs = const <String>{};
      calls = const <String>{};
    }
    for (final String ref in fieldRefsIn(parse.expression)) {
      if (names.contains(ref)) continue;
      if (operandRefs.contains(ref) && descendantOperands.contains(ref)) {
        continue;
      }
      return StatusUnresolved(ref);
    }
    final bool Function(String) isKnown = functionNameLookup(functions);
    for (final String name in calls) {
      if (!isKnown(name)) return StatusUnknownFunction(name);
    }
    return const StatusValid();
  }
  final String t = text.trim();
  if (t.length >= 2 && t.startsWith('{') && t.endsWith('}')) {
    return const StatusSyntaxError();
  }
  return const StatusValid();
}

class _ExpressionEditorDialog extends StatefulWidget {
  const _ExpressionEditorDialog({
    required this.initialText,
    required this.resolvableNames,
    required this.fields,
    this.descendantOperands = const <String>{},
    this.descendantFields = const <FieldDef>[],
    this.functions = const <JetFunction>[],
  });

  final String initialText;
  final Set<String> resolvableNames;
  final List<FieldDef> fields;

  /// Descendant leaf names valid as aggregate operands. Empty when
  /// no schema or the band has no nested collections.
  final Set<String> descendantOperands;

  /// Fx palette choices for descendant operands — rendered marked as deeper
  /// fields. Empty when [descendantOperands] is empty.
  final List<FieldDef> descendantFields;

  /// The host's own functions: offered in the palette, accepted by the status.
  final List<JetFunction> functions;

  @override
  State<_ExpressionEditorDialog> createState() =>
      _ExpressionEditorDialogState();
}

class _ExpressionEditorDialogState extends State<_ExpressionEditorDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialText);
  EditorStatus _status = const StatusValid();

  /// What the palettes are narrowed to; blank shows everything.
  String _query = '';

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChange);
    _status = _computeStatus();
  }

  EditorStatus _computeStatus() =>
      statusFor(_controller.text, widget.resolvableNames,
          descendantOperands: widget.descendantOperands,
          functions: widget.functions);

  void _onChange() => setState(() => _status = _computeStatus());

  /// Inserts [snippet] at the caret (replacing any selection) and moves the
  /// caret to [caretInSnippet] within it.
  void _insertAtCaret(String snippet, int caretInSnippet) {
    final TextEditingValue v = _controller.value;
    final int start = v.selection.start < 0 ? v.text.length : v.selection.start;
    final int end = v.selection.end < 0 ? v.text.length : v.selection.end;
    final String next = v.text.replaceRange(start, end, snippet);
    _controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(
        offset: (start + caretInSnippet).clamp(0, next.length),
      ),
    );
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onChange)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final JetPrintLocalizations l10n = JetPrintLocalizations.of(context);
    return ShadSheet(
      constraints: const BoxConstraints(maxWidth: 440),
      // We lay out our own fixed header + scroll region, so the sheet must not
      // wrap the child in its own scroll view.
      scrollable: false,
      // Cancel button replaces the default top-right close (X) — hide it.
      closeIcon: const SizedBox.shrink(),
      // Trim the default all-24 padding: no bottom so scroll content runs to
      // the edge.
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Fixed header: title + actions. Never scrolls.
          Row(
            children: <Widget>[
              Expanded(
                child: Text(l10n.exprEditorTitle,
                    style: ShadTheme.of(context).textTheme.large),
              ),
              ShadButton.outline(
                key: const ValueKey<String>('$_k.cancel'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.exprEditorCancel),
              ),
              const SizedBox(width: 8),
              ShadButton(
                key: const ValueKey<String>('$_k.insert'),
                onPressed: () => Navigator.of(context).pop(_controller.text),
                child: Text(l10n.exprEditorInsert),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Fixed expression input + status. Never scrolls.
          ShadInput(
            key: const ValueKey<String>('$_k.input'),
            controller: _controller,
            maxLines: 4,
            minLines: 2,
          ),
          const SizedBox(height: 8),
          _StatusLine(status: _status, l10n: l10n),
          const SizedBox(height: 12),
          // Fixed search. Never scrolls.
          ShadInput(
            key: const ValueKey<String>('$_k.search'),
            leading: const Icon(LucideIcons.search, size: 14),
            placeholder: Text(l10n.exprEditorSearchHint),
            onChanged: (String v) => setState(() => _query = v),
          ),
          const SizedBox(height: 12),
          // Only the field + function palettes scroll.
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _palettes(l10n),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The palettes narrowed to [_query], each under its heading. One that has
  /// nothing to offer has no heading either.
  List<Widget> _palettes(JetPrintLocalizations l10n) {
    final bool Function(String) matches = paletteFilter(_query);
    final List<FieldDef> fields = <FieldDef>[
      for (final FieldDef f in widget.fields)
        if (matches(f.name)) f,
    ];
    final List<FieldDef> deepFields = <FieldDef>[
      for (final FieldDef f in widget.descendantFields)
        if (matches(f.name)) f,
    ];
    final List<ExpressionFunction> functions = <ExpressionFunction>[
      for (final ExpressionFunction f in <ExpressionFunction>[
        ...expressionFunctionCatalog,
        ...hostFunctionEntries(widget.functions),
      ])
        if (matches(
            '${f.name} ${expressionFunctionDescription(f, l10n) ?? ''}'))
          f,
    ];
    if (fields.isEmpty && deepFields.isEmpty && functions.isEmpty) {
      return <Widget>[
        Text(
          l10n.exprEditorNoMatches,
          key: const ValueKey<String>('$_k.noMatches'),
          style: TextStyle(
              fontSize: 13,
              color: ShadTheme.of(context).colorScheme.mutedForeground),
        ),
      ];
    }
    return <Widget>[
      if (fields.isNotEmpty || deepFields.isNotEmpty) ...<Widget>[
        Text(l10n.exprEditorFieldsLabel),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            for (final FieldDef f in fields)
              ShadButton.ghost(
                key: ValueKey<String>('$_k.field.${f.name}'),
                size: ShadButtonSize.sm,
                onPressed: () =>
                    _insertAtCaret('[${f.name}]', '[${f.name}]'.length),
                child: Text(f.name),
              ),
            // Descendant leaves — valid only inside an aggregate. Rendered
            // marked (↳, italic) and tooltip'd as "deeper" so they read
            // distinctly from in-scope fields.
            for (final FieldDef f in deepFields)
              ShadTooltip(
                builder: (BuildContext context) =>
                    Text(l10n.exprEditorDeeperFieldHint),
                child: ShadButton.ghost(
                  key: ValueKey<String>('$_k.deepField.${f.name}'),
                  size: ShadButtonSize.sm,
                  onPressed: () =>
                      _insertAtCaret('[${f.name}]', '[${f.name}]'.length),
                  child: Text('↳ ${f.name}',
                      style: const TextStyle(fontStyle: FontStyle.italic)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
      ],
      if (functions.isNotEmpty) ...<Widget>[
        Text(l10n.exprEditorFunctionsLabel),
        const SizedBox(height: 4),
        _FunctionPalette(
            l10n: l10n, functions: functions, onPick: _insertAtCaret),
      ],
    ];
  }
}

/// Whether a palette entry's text holds every word of [query], in any order.
///
/// Case does not matter, and neither does the dot of the Turkish i: whoever
/// types capitals gets `İ` or `I` by the keyboard they have.
bool Function(String text) paletteFilter(String query) {
  String fold(String s) =>
      s.replaceAll('İ', 'i').toLowerCase().replaceAll('ı', 'i');
  final List<String> words = <String>[
    for (final String w in fold(query).split(RegExp(r'\s+')))
      if (w.isNotEmpty) w,
  ];
  return (String text) {
    final String folded = fold(text);
    return words.every(folded.contains);
  };
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.status, required this.l10n});
  final EditorStatus status;
  final JetPrintLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final ShadColorScheme colors = ShadTheme.of(context).colorScheme;
    final (String text, Color color) = switch (status) {
      StatusValid() => (l10n.exprStatusValid, colors.primary),
      StatusSyntaxError() => (l10n.exprStatusSyntaxError, colors.destructive),
      StatusUnresolved(:final String name) => (
          l10n.exprStatusUnresolved(name),
          colors.destructive
        ),
      StatusUnknownFunction(:final String name) => (
          l10n.exprStatusUnknownFunction(name),
          colors.destructive
        ),
    };
    return Text(text,
        key: const ValueKey<String>('$_k.status'),
        style: TextStyle(color: color, fontSize: 12));
  }
}

class _FunctionPalette extends StatelessWidget {
  const _FunctionPalette(
      {required this.l10n, required this.functions, required this.onPick});
  final JetPrintLocalizations l10n;

  /// The entries to show, each with its [ExpressionFunction.group].
  final List<ExpressionFunction> functions;
  final void Function(String snippet, int caret) onPick;

  String _groupLabel(ExpressionFunctionGroup g) => switch (g) {
        ExpressionFunctionGroup.string => l10n.exprGroupString,
        ExpressionFunctionGroup.math => l10n.exprGroupMath,
        ExpressionFunctionGroup.logic => l10n.exprGroupLogic,
        ExpressionFunctionGroup.date => l10n.exprGroupDate,
        ExpressionFunctionGroup.aggregate => l10n.exprGroupAggregate,
        ExpressionFunctionGroup.page => l10n.exprGroupPage,
        ExpressionFunctionGroup.host => l10n.exprGroupHost,
      };

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final ExpressionFunctionGroup group
            in ExpressionFunctionGroup.values)
          if (functions
              .any((ExpressionFunction f) => f.group == group)) ...<Widget>[
            Padding(
              key: ValueKey<String>('$_k.group.${group.name}'),
              padding: const EdgeInsets.only(top: 6, bottom: 2),
              child: Text(_groupLabel(group),
                  style: const TextStyle(fontSize: 11)),
            ),
            for (final ExpressionFunction f in functions)
              if (f.group == group)
                _FunctionRow(
                  // MIN/MAX appear in BOTH math and aggregate groups — key by
                  // name AND group so the two rows don't collide.
                  key: ValueKey<String>('$_k.fn.${f.name}.${group.name}'),
                  function: f,
                  description: expressionFunctionDescription(f, l10n),
                  onPressed: () => onPick(f.insertSnippet, f.caretOffset),
                ),
          ],
      ],
    );
  }
}

/// One function: its signature, and below it what it gives. A host function has
/// no description and shows its signature alone.
class _FunctionRow extends StatelessWidget {
  const _FunctionRow({
    required this.function,
    required this.description,
    required this.onPressed,
    super.key,
  });
  final ExpressionFunction function;
  final String? description;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final String? description = this.description;
    return ShadButton.ghost(
      // Zero lets the button take the height of its text, which may wrap.
      height: 0,
      expands: true,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      onPressed: onPressed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(function.signature, textAlign: TextAlign.start),
          if (description != null)
            Text(
              description,
              textAlign: TextAlign.start,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.normal,
                color: ShadTheme.of(context).colorScheme.mutedForeground,
              ),
            ),
        ],
      ),
    );
  }
}
