final _heading = RegExp(r'^#+ `([^`]+)`\s*$', multiLine: true);
final _setting = RegExp(r'\bSATCHEL_[A-Z_]*[A-Z]\b');

/// The `SATCHEL_` settings named in [source].
Set<String> settingsIn(String source) => {
  for (final match in _setting.allMatches(source)) match[0]!,
};

/// What is wrong with the tool reference in [docs], given the [tools] and
/// [settings] that exist.
///
/// A tool has a heading with nothing but its path in backticks.
List<String> toolDocProblems({
  required String docs,
  required Set<String> tools,
  required Set<String> settings,
}) {
  final described = {for (final match in _heading.allMatches(docs)) match[1]!};
  final named = settingsIn(docs);
  return [
    for (final tool in tools.difference(described)) 'No entry for $tool',
    for (final tool in described.difference(tools)) '$tool does not exist',
    for (final name in settings.difference(named)) 'No mention of $name',
    for (final name in named.difference(settings)) '$name is not used',
  ];
}
