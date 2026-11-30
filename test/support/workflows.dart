final _uses = RegExp(r'^\s*(?:- )?uses: *(\S+)', multiLine: true);
final _pinned = RegExp(r'@[0-9a-f]{40}$');
final _readOnly = RegExp(r'^permissions:\n  contents: read$', multiLine: true);
final _canWrite = RegExp(r': *(?:write|write-all)$', multiLine: true);

/// What is wrong with the workflow in [source], which has Unix line endings.
List<String> workflowProblems(String source) {
  // Each part starts right after the name of the action.
  final uploads = source.split('actions/upload-artifact@').skip(1).map(_step);
  return [
    for (final match in _uses.allMatches(source))
      if (match[1] case final action?
          when !action.startsWith('./') && !_pinned.hasMatch(action))
        '$action is not pinned by commit',
    if (source.contains('pull_request_target')) 'uses pull_request_target',
    if (!_readOnly.hasMatch(source) || _canWrite.hasMatch(source))
      'does not limit permissions to reading',
    for (final upload in uploads) ...[
      if (!upload.contains('retention-days: 7\n'))
        'an upload is not kept for 7 days',
      if (!upload.contains('if-no-files-found: error\n'))
        'an upload may find no files',
    ],
  ];
}

/// [text] up to the next step.
String _step(String text) => text.split(RegExp(r'^\s*- ', multiLine: true))[0];
