/// What a file the user wants to use as the adhan has to pass.
library;

/// 20 MB: enough for several minutes of audio, small enough that the copy
/// into the app is instant and the app does not fill the phone.
const adhanImportMaxBytes = 20 * 1024 * 1024;

const adhanImportExtensions = <String>['mp3', 'wav', 'm4a', 'aac', 'ogg'];

/// Why [name] cannot be used, in the words the settings screen shows, or
/// null when it can.
String? adhanImportError({required String name, required int bytes}) {
  final extension =
      name.contains('.') ? name.split('.').last.toLowerCase() : '';
  if (!adhanImportExtensions.contains(extension)) {
    return 'الملف لازم يكون صوت: ${adhanImportExtensions.join(' أو ')}.';
  }
  if (bytes <= 0) {
    return 'الملف فاضي أو مش مقروء.';
  }
  if (bytes > adhanImportMaxBytes) {
    final mb = (bytes / (1024 * 1024)).toStringAsFixed(1);
    return 'الملف $mb ميجا، والحد الأقصى ٢٠ ميجا.';
  }
  return null;
}
