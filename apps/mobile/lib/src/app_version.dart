/// The version this build reports to the update check.
///
/// `.github/workflows/build-apk.yml` reads `version:` from
/// `apps/mobile/pubspec.yaml` and passes both halves in as
/// `--dart-define`, so a released APK always knows its own version and can
/// never claim to be newer than it is. The defaults below are the pubspec
/// values at the time of writing; `app_version_test.dart` fails the gate if
/// they drift from `pubspec.yaml`.
const String appVersionName = String.fromEnvironment(
  'SAKINA_VERSION_NAME',
  defaultValue: '1.1.0',
);

const int appVersionCode = int.fromEnvironment(
  'SAKINA_VERSION_CODE',
  defaultValue: 2,
);
