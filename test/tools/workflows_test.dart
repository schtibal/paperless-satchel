import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../tools/release_check.dart';
import '../support/workflows.dart';

void main() {
  group('workflowProblems', () {
    final sha = 'a' * 40;
    String workflow({
      String trigger = 'pull_request',
      String permissions = 'permissions:\n  contents: read\n',
      String steps = '',
    }) => 'on:\n  $trigger:\n\n$permissions\njobs:\n$steps';

    test('accepts pinned and local actions', () {
      expect(
        workflowProblems(
          workflow(steps: '  - uses: a/b@$sha # v1\n  - uses: ./c\n'),
        ),
        isEmpty,
      );
    });

    test('finds an action that is not pinned by commit', () {
      expect(workflowProblems(workflow(steps: '  - uses: a/b@v7\n')), [
        'a/b@v7 is not pinned by commit',
      ]);
    });

    test('finds pull_request_target', () {
      expect(workflowProblems(workflow(trigger: 'pull_request_target')), [
        'uses pull_request_target',
      ]);
    });

    test('finds missing permissions', () {
      expect(workflowProblems(workflow(permissions: '')), [
        'does not limit permissions to reading',
      ]);
    });

    test('finds permission to write, in the workflow or a job', () {
      for (final source in [
        workflow(permissions: 'permissions:\n  contents: write\n'),
        workflow(steps: '  a:\n    permissions:\n      issues: write\n'),
        workflow(steps: '  a:\n    permissions: write-all\n'),
      ]) {
        expect(workflowProblems(source), [
          'does not limit permissions to reading',
        ]);
      }
    });

    const comment =
        '  a:\n    permissions:\n      pull-requests: write\n    steps:\n';

    test('accepts a job that only comments on the pull request', () {
      expect(
        workflowProblems(workflow(steps: '$comment      - run: gh api\n')),
        isEmpty,
      );
    });

    test('finds a job that comments, and runs actions or has secrets', () {
      for (final step in [
        '      - uses: ./c\n',
        '      - run: gh api\n        env:\n          A: \${{ secrets.A }}\n',
      ]) {
        expect(workflowProblems(workflow(steps: '$comment$step')), [
          'does not limit permissions to reading',
        ]);
      }
    });

    test('finds permission to comment for the whole workflow', () {
      expect(
        workflowProblems(
          workflow(
            permissions:
                'permissions:\n  contents: read\n  pull-requests: write\n',
          ),
        ),
        ['does not limit permissions to reading'],
      );
    });

    test('finds an upload without a limit, or that may be empty', () {
      expect(
        workflowProblems(
          workflow(steps: '  - uses: actions/upload-artifact@$sha\n'),
        ),
        ['an upload is not kept for 7 days', 'an upload may find no files'],
      );
    });

    test('checks each upload', () {
      const complete =
          '    with:\n'
          '      retention-days: 7\n'
          '      if-no-files-found: error\n';
      final upload = '  - uses: actions/upload-artifact@$sha\n';
      expect(workflowProblems(workflow(steps: '$upload$complete')), isEmpty);
      expect(workflowProblems(workflow(steps: '$upload$complete$upload')), [
        'an upload is not kept for 7 days',
        'an upload may find no files',
      ]);
    });
  });

  test('the workflows have no problems', () {
    final files = Directory(p.join('.github', 'workflows'))
        .listSync()
        .whereType<File>()
        .toList();
    expect(files, isNotEmpty);
    for (final file in files) {
      expect(workflowProblems(_read(file.path)), isEmpty, reason: file.path);
    }
  });

  test('the comment links both builds, and skips when they are skipped', () {
    final source = _read(p.join('.github', 'workflows', 'builds.yml'));
    for (final part in [
      'pull-requests: write\n',
      'needs: [android, windows]\n',
      "needs.android.result != 'skipped'",
      r'${{ needs.android.outputs.id }}',
      r'${{ needs.windows.outputs.id }}',
    ]) {
      expect(source, contains(part));
    }
  });

  test('both builds have marked settings, and are searched for them', () {
    final source = _read(p.join('.github', 'workflows', 'builds.yml'));
    for (final (part, count) in [
      ('--dart-define=SATCHEL_DEV_SERVER=$markedServer', 1),
      ('--dart-define=SATCHEL_DEV_USERNAME=$markedUsername', 1),
      (r'--release $MARKED_SETTINGS', 1),
      (r'--release --no-pub $env:MARKED_SETTINGS.Split()', 1),
      ('dart tools/release_check.dart ', 2),
    ]) {
      expect(part.allMatches(source), hasLength(count), reason: part);
    }
  });

  test('both builds skip forks and Dependabot', () {
    final source = _read(p.join('.github', 'workflows', 'builds.yml'));
    const own =
        'github.event.pull_request.head.repo.full_name == github.repository';
    const person = "github.event.pull_request.user.login != 'dependabot[bot]'";
    expect(own.allMatches(source), hasLength(2));
    expect(person.allMatches(source), hasLength(2));
    expect('actions/upload-artifact@'.allMatches(source), hasLength(2));
  });
}

String _read(String path) =>
    File(path).readAsStringSync().replaceAll('\r\n', '\n');
