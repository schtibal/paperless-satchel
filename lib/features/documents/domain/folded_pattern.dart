import 'package:paperless_satchel/core/text/fold.dart';

final _space = RegExp(r'\s');
final _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Finds [text] in a page's text ignoring case, diacritics and how words are
/// spaced, also across lines. Matches are in the page's own text, so that
/// their places are right.
class FoldedPattern implements Pattern {
  FoldedPattern(this.text)
    : _folded = fold(text).replaceAll(RegExp(r'\s+'), ' ').trim();

  final String text;
  final String _folded;
  bool _sawText = false;

  /// Whether any text that was searched had letters, or digits.
  bool get sawText => _sawText;

  @override
  Iterable<Match> allMatches(String string, [int start = 0]) {
    final page = _FoldedText(string);
    if (!_sawText && _letterOrDigit.hasMatch(page.text)) _sawText = true;
    if (_folded.isEmpty) return const [];
    final matches = <Match>[];
    for (
      var at = page.text.indexOf(_folded);
      at >= 0;
      at = page.text.indexOf(_folded, at + 1)
    ) {
      final from = page.starts[at];
      if (from < start) continue;
      matches.add(
        _Match(this, string, from, page.ends[at + _folded.length - 1]),
      );
      // Matches do not overlap.
      at += _folded.length - 1;
    }
    return matches;
  }

  @override
  Match? matchAsPrefix(String string, [int start = 0]) {
    for (final match in allMatches(string, start)) {
      if (match.start == start) return match;
    }
    return null;
  }

  // Each search is a new one.
  @override
  bool operator ==(Object other) =>
      other is FoldedPattern && other.text == text;

  @override
  int get hashCode => text.hashCode;
}

/// A page's text folded, with where each of its characters came from.
class _FoldedText {
  _FoldedText(String original) {
    final out = StringBuffer();
    var index = 0;
    var inSpace = false;
    for (final rune in original.runes) {
      final char = String.fromCharCode(rune);
      final end = index + char.length;
      if (_space.hasMatch(char)) {
        // A run of spaces and line breaks is one space.
        if (inSpace) {
          ends[ends.length - 1] = end;
        } else {
          out.write(' ');
          starts.add(index);
          ends.add(end);
        }
        inSpace = true;
      } else {
        inSpace = false;
        for (final unit in fold(char).codeUnits) {
          out.writeCharCode(unit);
          starts.add(index);
          ends.add(end);
        }
      }
      index = end;
    }
    text = out.toString();
  }

  late final String text;

  /// Where the character at each place of [text] starts and ends in the
  /// original.
  final starts = <int>[];
  final ends = <int>[];
}

class _Match implements Match {
  _Match(this.pattern, this.input, this.start, this.end);

  @override
  final Pattern pattern;

  @override
  final String input;

  @override
  final int start;

  @override
  final int end;

  @override
  String? group(int group) => group == 0 ? input.substring(start, end) : null;

  @override
  String? operator [](int group) => this.group(group);

  @override
  List<String?> groups(List<int> groupIndices) => [
    for (final index in groupIndices) group(index),
  ];

  @override
  int get groupCount => 0;
}
