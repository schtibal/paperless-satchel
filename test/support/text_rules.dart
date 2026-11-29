import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'violation.dart';

/// Widgets whose first argument is shown to the user.
const _textWidgets = {'Text', 'SelectableText'};

/// Named arguments that are shown or read out to the user.
const _textArguments = {
  'counterText',
  'errorText',
  'helperText',
  'hintText',
  'label',
  'labelText',
  'message',
  'prefixText',
  'semanticLabel',
  'semanticsLabel',
  'subtitle',
  'suffixText',
  'text',
  'title',
  'tooltip',
};

final _letter = RegExp(r'\p{L}', unicode: true);

/// Finds text that should come from the localization files, and text built by
/// joining strings. It sees literals, not text held in a variable.
List<Violation> checkText(String path, String source) {
  final parsed = parseString(content: source, throwIfDiagnostics: false);
  final violations = <Violation>[];
  parsed.unit.accept(
    _ArgumentVisitor((expression) {
      for (final bad in _hardCoded(expression)) {
        violations.add(
          Violation.at(
            bad,
            parsed: parsed,
            path: path,
            rule: 'hard-coded-text',
            detail: bad.toSource(),
          ),
        );
      }
    }),
  );
  return violations;
}

/// The parts of a user-facing [expression] that are hard-coded or joined.
Iterable<Expression> _hardCoded(Expression expression) sync* {
  switch (expression) {
    case StringInterpolation():
      yield expression;
    case StringLiteral(:final stringValue?):
      if (_letter.hasMatch(stringValue)) yield expression;
    case AdjacentStrings():
      yield expression;
    case ParenthesizedExpression(expression: final inner):
      yield* _hardCoded(inner);
    case ConditionalExpression(:final thenExpression, :final elseExpression):
      yield* _hardCoded(thenExpression);
      yield* _hardCoded(elseExpression);
    case BinaryExpression(:final operator, :final leftOperand):
      if (operator.type == TokenType.PLUS) {
        yield expression;
      } else if (operator.type == TokenType.QUESTION_QUESTION) {
        yield* _hardCoded(leftOperand);
        yield* _hardCoded(expression.rightOperand);
      }
    default:
      break;
  }
}

/// Visits every expression in a user-facing position. Without type
/// information, `Text('a')` parses as a method call and `const Text('a')` as a
/// constructor call.
class _ArgumentVisitor extends RecursiveAstVisitor<void> {
  _ArgumentVisitor(this.onText);

  final void Function(Expression expression) onText;

  @override
  void visitArgumentList(ArgumentList node) {
    final name = switch (node.parent) {
      MethodInvocation(target: null, :final methodName) => methodName.name,
      InstanceCreationExpression(:final constructorName) =>
        constructorName.type.name.lexeme,
      _ => null,
    };
    final first = node.arguments.firstOrNull;
    if (_textWidgets.contains(name) && first is Expression) onText(first);
    super.visitArgumentList(node);
  }

  @override
  void visitNamedArgument(NamedArgument node) {
    if (_textArguments.contains(node.name.lexeme)) {
      onText(node.argumentExpression);
    }
    super.visitNamedArgument(node);
  }
}
