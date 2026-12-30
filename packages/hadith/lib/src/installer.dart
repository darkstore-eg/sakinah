import 'bundle.dart';
import 'dataset.dart';
import 'dataset_version.dart';
import 'problem.dart';
import 'store.dart';

/// What an install did.
final class HadithInstallResult {
  const HadithInstallResult({
    required this.dataset,
    required this.previousVersion,
  });

  final HadithDataset dataset;

  /// The version that was installed before, or null when this is the first.
  final DatasetVersion? previousVersion;

  bool get replaced => previousVersion != null;

  /// True when the new dataset is the same version as the installed one.
  bool get isSameVersion => previousVersion == dataset.version;
}

/// Installs, replaces and removes a bundled dataset.
///
/// A dataset is always replaced wholesale, never patched record by record.
/// A lower version is refused by default, so an old file cannot silently
/// roll the section back.
final class HadithInstaller {
  const HadithInstaller(this.store);

  final HadithDatasetStore store;

  Future<HadithInstallResult> install(
    String datasetJson, {
    bool allowDowngrade = false,
  }) async {
    final bundle = HadithBundle.fromJsonString(datasetJson);
    final dataset = HadithDataset.fromBundle(bundle);
    final previousVersion = await installedVersion();
    if (!allowDowngrade &&
        previousVersion != null &&
        dataset.version < previousVersion) {
      throw HadithDatasetException([
        HadithProblem(
          'dataset_downgrade',
          'الإصدار ${dataset.version} أقدم من المثبّت '
              '($previousVersion)؛ مش بننزّل نسخة أقدم بدون طلب صريح.',
        ),
      ]);
    }
    await store.write(datasetJson);
    return HadithInstallResult(
      dataset: dataset,
      previousVersion: previousVersion,
    );
  }

  /// The installed dataset's version, or null when nothing usable is
  /// installed. A corrupt document reports null here; the loader is what
  /// surfaces the corruption.
  Future<DatasetVersion?> installedVersion() async {
    final raw = await store.read();
    if (raw == null) return null;
    try {
      return HadithBundle.fromJsonString(raw).version;
    } on Object {
      return null;
    }
  }

  /// Deletes the dataset. This is the licence-ends path: after it, the
  /// section has no records to show.
  Future<void> remove() => store.delete();
}
