/// File-backed stores for the dataset and the saved list.
///
/// Kept out of the package barrel so a web build that never touches the file
/// system cannot pull `dart:io` in by accident.
library;

import 'dart:io';

import 'src/store.dart';

/// One JSON document in one file. Deleting the file is the whole deletion
/// path: no other copy of the data is kept.
final class FileDatasetStore implements HadithDatasetStore {
  const FileDatasetStore(this.file);

  final File file;

  @override
  Future<String?> read() async =>
      await file.exists() ? await file.readAsString() : null;

  @override
  Future<void> write(String datasetJson) async {
    await file.parent.create(recursive: true);
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(datasetJson, flush: true);
    await temporary.rename(file.path);
  }

  @override
  Future<void> delete() async {
    if (await file.exists()) await file.delete();
  }
}

/// The saved ids in one file, one id per line.
final class FileSavedStore implements HadithSavedStore {
  const FileSavedStore(this.file);

  final File file;

  @override
  Future<Set<String>> load() async {
    if (!await file.exists()) return <String>{};
    final text = await file.readAsString();
    return {
      for (final line in text.split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    };
  }

  @override
  Future<void> save(Set<String> ids) async {
    await file.parent.create(recursive: true);
    final sorted = ids.toList()..sort();
    await file.writeAsString(sorted.join('\n'), flush: true);
  }
}
