import 'bundle.dart';
import 'dataset.dart';
import 'problem.dart';
import 'store.dart';

/// The outcome of reading the dataset slot.
sealed class HadithLoad {
  const HadithLoad();
}

/// Nothing is installed. This is the app's state today: no hadith data is
/// bundled until the approved sources' data is available.
final class HadithLoadEmpty extends HadithLoad {
  const HadithLoadEmpty();
}

/// A usable dataset.
final class HadithLoadReady extends HadithLoad {
  const HadithLoadReady(this.dataset);

  final HadithDataset dataset;
}

/// Something is installed but cannot be used. The section says so instead of
/// showing an empty list, because "no data" and "broken data" are different
/// things and the reader is owed the difference.
final class HadithLoadFailed extends HadithLoad {
  const HadithLoadFailed({required this.messageAr, this.problems = const []});

  final String messageAr;
  final List<HadithProblem> problems;
}

Future<HadithLoad> loadHadithDataset(HadithDatasetStore store) async {
  final String? raw;
  try {
    raw = await store.read();
  } on Object catch (error) {
    return HadithLoadFailed(messageAr: 'تعذّر قراءة بيانات الأحاديث: $error');
  }
  if (raw == null) return const HadithLoadEmpty();
  try {
    return HadithLoadReady(
      HadithDataset.fromBundle(HadithBundle.fromJsonString(raw)),
    );
  } on HadithDatasetException catch (error) {
    return HadithLoadFailed(
      messageAr: 'بيانات الأحاديث المثبّتة غير صالحة: ${error.summaryAr}',
      problems: error.problems,
    );
  } on FormatException catch (error) {
    return HadithLoadFailed(
      messageAr: 'ملف بيانات الأحاديث مش مقروء: ${error.message}',
    );
  }
}
