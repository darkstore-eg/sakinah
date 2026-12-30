/// Where an installed dataset lives, and where the user's saved ids live.
///
/// Both are interfaces so the section is testable without a device, and so
/// the app decides the storage. The dataset is one JSON document: installing
/// replaces it whole, and deleting removes it whole, which is what the
/// licence needs to be able to do.
library;

import 'dart:async';

/// The single slot holding the installed dataset document.
abstract interface class HadithDatasetStore {
  /// The installed document, or null when nothing is installed.
  Future<String?> read();

  /// Replaces whatever is installed.
  Future<void> write(String datasetJson);

  /// Removes the dataset. Safe when nothing is installed.
  Future<void> delete();
}

/// The ids the user saved («المحفوظة»), kept on the device.
abstract interface class HadithSavedStore {
  Future<Set<String>> load();
  Future<void> save(Set<String> ids);
}

/// In-memory dataset store. Used by the app until a real dataset exists, and
/// by every test that is not about persistence.
final class MemoryDatasetStore implements HadithDatasetStore {
  MemoryDatasetStore([this._raw]);

  String? _raw;

  String? get current => _raw;

  @override
  Future<String?> read() async => _raw;

  @override
  Future<void> write(String datasetJson) async {
    _raw = datasetJson;
  }

  @override
  Future<void> delete() async {
    _raw = null;
  }
}

/// In-memory saved list.
final class MemorySavedStore implements HadithSavedStore {
  MemorySavedStore([Set<String>? initial]) : _ids = {...?initial};

  Set<String> _ids;

  @override
  Future<Set<String>> load() async => {..._ids};

  @override
  Future<void> save(Set<String> ids) async {
    _ids = {...ids};
  }
}
