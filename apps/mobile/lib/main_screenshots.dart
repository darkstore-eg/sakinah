import 'package:material_ui/material_ui.dart';
import 'package:sakina_update/sakina_update.dart';
import 'package:sakina_core/sakina_core.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';

import 'main.dart';
import 'src/compass_source.dart';


/// The composition root the store screenshots are taken from.
///
/// It is the shipped app with two differences and nothing else: the red DEBUG
/// ribbon is off, and the state a screenshot cannot get from a phone is
/// injectable (the clock, and the compass). The real app is untouched: the
/// release build has no ribbon to turn off, and [SakinaApp] defaults to on.
///
/// This entry point is not built into anything: `flutter run -t
/// lib/main_screenshots.dart` runs it on a device, and the screenshot test
/// pumps it with a fixed surface so the pixels are reproducible.
class SakinaScreenshotsApp extends StatelessWidget {
  const SakinaScreenshotsApp({
    super.key,
    this.now,
    this.compassSource,
  });

  /// Frozen clock, so the prayer times in a capture do not move with the
  /// hour the screenshot was taken.
  final DateTime Function()? now;

  /// A compass that reports a heading, so the qibla screen shows a needle
  /// instead of "no sensor".
  final CompassSource? compassSource;

  @override
  Widget build(BuildContext context) => SakinaApp(
    updateChecker: const _UnknownUpdateChecker(),
    settingsStore: MemorySettingsStore(),
    compassSource: compassSource,
    now: now,
    showDebugBanner: false,
  );
}

final class _UnknownUpdateChecker implements UpdateChecker {
  const _UnknownUpdateChecker();

  @override
  Future<Result<UpdateInfo>> check({
    required UpdatePlatform platform,
    required String currentVersion,
    required int currentVersionCode,
  }) async => const Success(UpdateInfo.unknown());
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(SakinaScreenshotsApp(now: DateTime.now));
}
