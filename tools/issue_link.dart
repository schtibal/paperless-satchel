// Prints the issue number linked in the PR_BODY environment variable.
// Exits with 1 when there is none.
import 'dart:io';

void main() {
  final issue = linkedIssue(Platform.environment['PR_BODY'] ?? '');
  if (issue == null) {
    stderr.writeln('Link an issue, for example "Closes #12" or "Part of #12".');
    exitCode = 1;
    return;
  }
  stdout.writeln(issue);
}

final _comment = RegExp('<!--.*?(-->|\$)', dotAll: true);
final _link = RegExp(
  r'\b(?:close[sd]?|fix(?:e[sd])?|resolve[sd]?|refs|part of):?\s+#(\d+)\b',
  caseSensitive: false,
);

/// The first issue linked in [body], ignoring HTML comments.
int? linkedIssue(String body) {
  final match = _link.firstMatch(body.replaceAll(_comment, ''));
  return match == null ? null : int.parse(match.group(1)!);
}
