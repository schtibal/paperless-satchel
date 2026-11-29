import 'dart:convert';
import 'dart:io';

const _endings = {
  '__exported_thumbnail_name__': '-thumbnail',
  '__exported_archive_name__': '-archive',
  '__exported_file_name__': '',
};

typedef FileNamePlan = ({
  List<Map<String, Object?>> records,
  Map<String, String> renames,
});

/// Names each exported file after its document's ID. The server names them
/// after titles, which can be too long or unusual for some file systems.
FileNamePlan planFileNames(List<Map<String, Object?>> records) {
  final renames = <String, String>{};
  final renamed = [
    for (final record in records)
      {
        ...record,
        for (final MapEntry(:key, value: ending) in _endings.entries)
          if (record[key] case final String name)
            key: renames[name] = _newName(record['pk']! as int, ending, name),
      },
  ];
  return (records: renamed, renames: renames);
}

String _newName(int id, String ending, String name) {
  final extension = name.substring(name.lastIndexOf('.'));
  return '${'$id'.padLeft(4, '0')}$ending$extension';
}

/// Renames the files of the export in [directory], and updates its manifest.
Future<void> tidyExport(Directory directory) async {
  File file(String name) => File.fromUri(
    directory.uri.resolveUri(Uri(pathSegments: name.split('/'))),
  );

  final manifest = file('manifest.json');
  final records = jsonDecode(await manifest.readAsString()) as List<Object?>;
  final plan = planFileNames(records.cast<Map<String, Object?>>());
  for (final MapEntry(key: from, value: to) in plan.renames.entries) {
    await file(from).rename(file(to).path);
  }
  const encoder = JsonEncoder.withIndent(' ');
  await manifest.writeAsString('${encoder.convert(plan.records)}\n');
}
