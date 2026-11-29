import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';

/// A place in the source that breaks a rule.
class Violation {
  const Violation({
    required this.path,
    required this.line,
    required this.rule,
    required this.detail,
  });

  factory Violation.at(
    AstNode node, {
    required ParseStringResult parsed,
    required String path,
    required String rule,
    required String detail,
  }) {
    return Violation(
      path: path,
      line: parsed.lineInfo.getLocation(node.offset).lineNumber,
      rule: rule,
      detail: detail,
    );
  }

  final String path;
  final int line;
  final String rule;
  final String detail;

  @override
  String toString() => '$path:$line [$rule] $detail';
}
